//
//  PaymentsScreenTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
struct PaymentsScreenTests {
    private var money: MoneyFormatter {
        Formatters.current.money
    }
    
    @Test func theOpenSegmentIsSplitIntoActiveEndedAndPaused() throws {
        let usage = try Usage.premium()
        _ = try usage.payment("Netflix", 100, first: "2026-01-15")
        _ = try usage.payment("Spotify", 200, first: "2026-01-05")
        _ = try usage.payment("Курс", 300, first: "2026-01-10", last: "2026-06-10")
        _ = try paused("Кино", in: usage)
        _ = try usage.payment("Аренда", 45_000, kind: .expense, first: "2026-01-01")
        let screen = usage.run { PaymentsViewModel() }
        let pausedCount = 1
        
        #expect(names(screen) == [["Spotify", "Netflix"], ["Курс"], ["Кино"]])
        #expect(screen.sections.map(\.title) == ["", screen.endedTitle, screen.pausedTitle])
        #expect(screen.header?.amount == money.strings(Decimal(300), code: "RUB"))
        #expect(screen.header?.title == CostMode.timeAdjusted.title(for: .month))
        #expect(screen.pausedText == L10n("\(pausedCount) Payments.paused"))
        
        screen.segment = .bills
        
        #expect(names(screen) == [["Аренда"]])
        #expect(screen.header?.amount == money.strings(Decimal(45_000), code: "RUB"))
        #expect(screen.pausedText == nil)
        
        screen.segment = .spends
        
        #expect(screen.sections.isEmpty)
        #expect(screen.header?.title == nil)
    }
    
    @Test func paymentsOverTheFreeLimitAreLockedAndLeftOutOfTheSum() throws {
        let usage = try Usage()
        _ = try usage.payment("Netflix", 100, first: "2026-01-15", minutesAgo: 3)
        _ = try usage.payment("Аренда", 45_000, kind: .expense, first: "2026-01-01", minutesAgo: 2)
        _ = try usage.payment("Spotify", 200, first: "2026-01-05", minutesAgo: 1)
        let screen = usage.run { PaymentsViewModel() }
        
        #expect(names(screen) == [["Netflix"]])
        #expect(screen.lockedItems.map(\.payment.name) == ["Spotify"])
        #expect(screen.header?.amount == money.strings(Decimal(100), code: "RUB"))
        
        screen.search.text = "Spotify"
        
        #expect(screen.lockedItems.isEmpty)
        #expect(screen.hasNoResults)
        
        screen.search.reset()
        screen.segment = .bills
        
        #expect(names(screen) == [["Аренда"]])
        #expect(screen.lockedItems.isEmpty)
    }
    
    @Test func groupingFollowsTheCategoryOrderWithUncategorisedLast() throws {
        let usage = try Usage.premium()
        let categories = usage.categories.categories(of: .subscription)
        _ = try subscription("Курс", 300, in: usage)
        usage.sorting.isGrouped = true
        let screen = usage.run { PaymentsViewModel() }
        
        #expect(screen.sections.map(\.title) == [""])
        #expect(screen.canReorder)
        
        _ = try subscription("Netflix", 100, category: categories[1], in: usage)
        _ = try subscription("Spotify", 200, category: categories[0], in: usage)
        
        #expect(names(screen) == [["Spotify"], ["Netflix"], ["Курс"]])
        #expect(screen.sections.map(\.title) == [categories[0].title, categories[1].title, PaymentCategory.noCategoryTitle])
        #expect(!screen.canReorder)
        
        screen.isGrouped = false
        
        #expect(screen.sections.count == 1)
        #expect(screen.canReorder)
        #expect(!usage.sorting.isGrouped)
    }
    
    @Test func aChosenCategoryNarrowsTheRowsAndTheSumWhileItHasAShare() throws {
        let usage = try Usage.premium()
        let categories = usage.categories.categories(of: .subscription)
        let netflix = try subscription("Netflix", 100, category: categories[0], first: "2026-01-05", in: usage)
        _ = try subscription("Spotify", 200, category: categories[1], first: "2026-01-10", in: usage)
        _ = try subscription("YouTube", 300, category: categories[1], first: "2026-01-15", in: usage)
        let screen = usage.run { PaymentsViewModel() }
        
        screen.focus.id = categories[0].id.uuidString
        screen.keepFocus()
        
        #expect(names(screen) == [["Netflix"]])
        #expect(screen.header?.amount == money.strings(Decimal(100), code: "RUB"))
        #expect(!screen.canReorder)
        
        try usage.payments.delete(netflix)
        screen.keepFocus()
        
        #expect(screen.focus.id == nil)
        #expect(names(screen) == [["Spotify", "YouTube"]])
        #expect(screen.header?.amount == money.strings(Decimal(500), code: "RUB"))
    }
    
    @Test func onlyANewPaymentHiddenByTheFocusClearsIt() throws {
        let usage = try Usage.premium()
        let categories = usage.categories.categories(of: .subscription)
        _ = try subscription("Netflix", 100, category: categories[0], in: usage)
        _ = try subscription("Spotify", 200, category: categories[1], in: usage)
        let screen = usage.run { PaymentsViewModel() }
        let chosen = categories[0].id.uuidString
        screen.focus.id = chosen
        
        _ = try usage.payment("Аренда", 45_000, kind: .expense, first: "2026-01-01")
        screen.revealLastAdded()
        
        #expect(screen.focus.id == chosen)
        
        _ = try subscription("Кино", 300, category: categories[0], in: usage)
        screen.revealLastAdded()
        
        #expect(screen.focus.id == chosen)
        
        _ = try subscription("YouTube", 400, category: categories[1], in: usage)
        screen.revealLastAdded()
        
        #expect(screen.focus.id == nil)
    }
    
    @Test func showingPausedPaymentsClearsTheFocusThatHidThem() throws {
        let usage = try Usage.premium()
        let categories = usage.categories.categories(of: .subscription)
        _ = try subscription("Netflix", 100, category: categories[0], in: usage)
        _ = try subscription("Spotify", 200, category: categories[1], in: usage)
        let cinema = try paused("Кино", category: categories[1], in: usage)
        let screen = usage.run { PaymentsViewModel() }
        screen.focus.id = categories[0].id.uuidString
        
        #expect(screen.firstPausedID == nil)
        #expect(screen.revealPaused() == cinema.id)
        #expect(screen.focus.id == nil)
    }
    
    @Test func searchPointsToTheOtherSegment() throws {
        let usage = try Usage()
        _ = try usage.payment("Netflix", 100, first: "2026-01-15")
        var rent = Fixture.payment(name: "Аренда", kind: .expense, amount: 45_000, first: "2026-01-01")
        rent.purpose = "Квартира на Невском"
        try usage.payments.save(rent)
        let screen = usage.run { PaymentsViewModel() }
        let found = 1
        
        screen.search.text = " квартира "
        
        #expect(screen.hasNoResults)
        #expect(screen.otherResultsText == L10n("\(found) Payments.Search.inBills"))
        #expect(screen.header?.title == nil)
        #expect(!screen.canReorder)
        
        screen.showOtherResults()
        
        #expect(screen.segment == .bills)
        #expect(names(screen) == [["Аренда"]])
        #expect(!screen.hasNoResults)
        #expect(screen.otherResultsText == nil)
        
        screen.search.text = "ипотека"
        
        #expect(screen.hasNoResults)
        #expect(screen.otherResultsText == nil)
    }
    
    @Test func draggingSavesTheWholeOrderAndSwitchesToTheManualSort() throws {
        let usage = try Usage.premium()
        _ = try usage.payment("Аренда", 45_000, kind: .expense, first: "2026-01-01")
        _ = try paused("Кино", in: usage)
        _ = try usage.payment("Netflix", 100, first: "2026-01-05")
        _ = try usage.payment("Spotify", 200, first: "2026-01-10")
        _ = try usage.payment("YouTube", 300, first: "2026-01-15")
        let screen = usage.run { PaymentsViewModel() }
        let active = try #require(screen.sections.first)
        
        #expect(names(screen) == [["Netflix", "Spotify", "YouTube"], ["Кино"]])
        
        usage.run { screen.move(from: IndexSet(integer: 2), to: 0, in: active) }
        let stored = try usage.reopened().payments.payments.sorted { $0.sortOrder < $1.sortOrder }
        
        #expect(screen.sort == .custom)
        #expect(names(screen) == [["YouTube", "Netflix", "Spotify"], ["Кино"]])
        #expect(stored.map(\.name) == ["YouTube", "Netflix", "Spotify", "Кино", "Аренда"])
        #expect(screen.moveSettler.moves == 1)
    }
    
    @Test func theNextDayEndsAPaymentWhoseLastChargeWasToday() throws {
        let usage = try Usage()
        _ = try usage.payment("Курс", 300, first: "2026-10-28", last: "2026-11-28")
        let screen = usage.run { PaymentsViewModel() }
        
        #expect(screen.sections.map(\.title) == [""])
        #expect(screen.header?.amount == money.strings(Decimal(300), code: "RUB"))
        
        usage.run(at: Fixture.moment("2026-11-29", 9)) { screen.refreshToday() }
        
        #expect(screen.sections.map(\.title) == [screen.endedTitle])
        #expect(screen.header?.amount == money.strings(Decimal(0), code: "RUB"))
    }
    
    @Test func aRequestedPaymentOpensOverACleanScreen() throws {
        let usage = try Usage()
        let netflix = try usage.payment("Netflix", 100, first: "2026-01-15")
        let screen = usage.run { PaymentsViewModel() }
        screen.isShowingCalculation = true
        screen.journal.isShowingMonths = true
        screen.journal.isShowingComparison = true
        screen.focus.id = "chosen"
        screen.journal.focus.id = "chosen"
        usage.router.paymentToOpen = netflix.id
        
        screen.openRequestedPayment()
        
        #expect(screen.actions.paymentToShow?.id == netflix.id)
        #expect(usage.router.paymentToOpen == nil)
        #expect(!screen.isShowingCalculation)
        #expect(!screen.journal.isShowingMonths)
        #expect(!screen.journal.isShowingComparison)
        #expect(screen.focus.id == nil)
        #expect(screen.journal.focus.id == nil)
        
        screen.actions.paymentToShow = nil
        usage.router.paymentToOpen = UUID()
        screen.openRequestedPayment()
        
        #expect(screen.actions.paymentToShow == nil)
        #expect(usage.router.paymentToOpen == nil)
    }
    
    @Test func requestedSpendsOpenTheCurrentMonth() throws {
        let usage = try Usage()
        let netflix = try usage.payment("Netflix", 100, first: "2026-01-15")
        let screen = usage.run { PaymentsViewModel() }
        screen.journal.month = Fixture.day("2026-09-01")
        screen.actions.paymentToShow = netflix
        
        screen.openRequestedSpends()
        
        #expect(screen.journal.month == Fixture.day("2026-09-01"))
        
        usage.router.isOpeningSpends = true
        screen.openRequestedSpends()
        
        #expect(screen.journal.month == Fixture.day("2026-11-01"))
        #expect(screen.actions.paymentToShow == nil)
        #expect(!usage.router.isOpeningSpends)
    }
    
    private func names(_ screen: PaymentsViewModel) -> [[String]] {
        screen.sections.map { $0.items.map(\.payment.name) }
    }
    
    private func subscription(_ name: String, _ amount: Decimal, category: PaymentCategory? = nil, first: String = "2026-01-15", in usage: Usage) throws -> Payment {
        var payment = Fixture.payment(name: name, amount: amount, first: first)
        payment.categoryID = category?.id
        try usage.payments.save(payment)
        return payment
    }
    
    private func paused(_ name: String, category: PaymentCategory? = nil, in usage: Usage) throws -> Payment {
        var payment = Fixture.payment(name: name, amount: 400, first: "2026-01-20")
        payment.categoryID = category?.id
        payment.isArchived = true
        payment.pauses = [PausePeriod(start: Fixture.day("2026-11-10"))]
        try usage.payments.save(payment)
        return payment
    }
}
