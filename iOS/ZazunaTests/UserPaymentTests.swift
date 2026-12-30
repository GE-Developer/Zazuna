//
//  UserPaymentTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
struct UserPaymentTests {
    private let editor = PaymentEditor()
    private let today = Usage.today
    
    @Test func newSubscriptionKeepsEveryFieldAfterRelaunch() throws {
        let usage = try Usage()
        let category = try #require(usage.categories.categories(of: .subscription).first)
        var draft = Fixture.payment(name: "  Netflix  ", amount: nil, code: "USD", first: "2026-02-03")
        draft.purpose = "  Family  "
        draft.website = " netflix.com "
        draft.categoryID = category.id
        draft.icon = .logo("netflix")
        draft.colorHex = "E50914"
        draft.reminder = .oneDay
        draft.lastBillDate = Fixture.day("2027-02-03")
        let payment = editor.edited(draft, amount: Decimal(string: "15.49"), from: draft)
        try usage.payments.save(payment)
        
        let stored = try #require(try usage.reopened().payments.payment(id: payment.id))
        
        #expect(stored.name == "Netflix")
        #expect(stored.purpose == "Family")
        #expect(stored.website == "netflix.com")
        #expect(stored.amount == Decimal(string: "15.49"))
        #expect(stored.currencyCode == "USD")
        #expect(stored.cycle == .monthly)
        #expect(stored.kind == .subscription)
        #expect(stored.firstBillDate == Fixture.day("2026-02-03"))
        #expect(stored.lastBillDate == Fixture.day("2027-02-03"))
        #expect(stored.categoryID == category.id)
        #expect(stored.icon == .logo("netflix"))
        #expect(stored.colorHex == "E50914")
        #expect(stored.reminder == .oneDay)
        #expect(!stored.isArchived)
    }
    
    @Test func priceRiseFromTodayKeepsPastChargesAtTheOldPrice() throws {
        let usage = try Usage()
        let original = try usage.payment("Spotify", 500, first: "2026-01-15")
        let raised = editor.priced(editor.edited(original, amount: 700, from: original), keepingOldPrice: true, from: original, today: today)
        try usage.payments.save(raised)
        
        let reopened = try usage.reopened()
        let history = try reopened.paymentHistory(original.id)
        let past = history.entries.filter { !$0.isUpcoming }
        
        #expect(past.count == 11)
        #expect(past.allSatisfy { $0.amount == 500 })
        #expect(history.entries.first { $0.isUpcoming }?.amount == 700)
        #expect(history.totalSpent == 5_500)
        #expect(try #require(reopened.month("2026-11-15")).outgoing.amount == 500)
        #expect(reopened.header(.subscription).amount == 700)
    }
    
    @Test func fixingThePriceRewritesTheWholeHistory() throws {
        let usage = try Usage()
        let original = try usage.payment("Spotify", 500, first: "2026-01-15")
        let raised = editor.priced(editor.edited(original, amount: 700, from: original), keepingOldPrice: true, from: original, today: Fixture.day("2026-06-01"))
        try usage.payments.save(raised)
        
        let draft = try #require(usage.payments.payment(id: original.id))
        let fixed = editor.priced(editor.edited(draft, amount: 800, from: draft), keepingOldPrice: false, from: draft, today: today)
        try usage.payments.save(fixed)
        
        let reopened = try usage.reopened()
        let history = try reopened.paymentHistory(original.id)
        
        #expect(try #require(reopened.payments.payment(id: original.id)).pastPrices.isEmpty)
        #expect(history.entries.allSatisfy { $0.amount == 800 })
        #expect(history.totalSpent == 8_800)
        #expect(try #require(reopened.month("2026-02-15")).outgoing.amount == 800)
    }
    
    @Test func markingADifferentPaidAmountChangesOnlyThatCharge() throws {
        let usage = try Usage()
        let payment = try usage.payment("Интернет", 1_000, kind: .expense, first: "2026-01-15")
        try usage.payments.setPaidAmount(1_200, on: Fixture.day("2026-10-15"), of: payment.id)
        
        let reopened = try usage.reopened()
        let history = try reopened.paymentHistory(payment.id)
        
        #expect(history.entries.first { $0.date == Fixture.day("2026-10-15") }?.amount == 1_200)
        #expect(history.entries.filter { !$0.isUpcoming && $0.amount == 1_000 }.count == 10)
        #expect(history.totalSpent == 11_200)
        #expect(try #require(reopened.month("2026-10-15")).outgoing.amount == 1_200)
        #expect(try #require(reopened.month("2026-09-15")).outgoing.amount == 1_000)
        #expect(reopened.header(.expense).amount == 1_000)
    }
    
    @Test func payingTodaysChargeMovesItOutOfStillToPay() throws {
        let usage = try Usage()
        let payment = try usage.payment("Аренда", 45_000, kind: .expense, first: "2026-01-28")
        let due = try #require(RecurrenceCalculator(calendar: Fixture.calendar).latestDueDate(for: payment, today: today))
        
        #expect(due == Fixture.day("2026-11-28"))
        #expect(usage.header(.expense, mode: .stillToPay).amount == 45_000)
        #expect(usage.header(.expense, mode: .billedSoFar).amount == 0)
        #expect(try usage.paymentHistory(payment.id).entries.first?.date == due)
        
        try usage.payments.setPaidAmount(45_000, on: due, of: payment.id)
        
        let reopened = try usage.reopened()
        let history = try reopened.paymentHistory(payment.id)
        
        #expect(reopened.header(.expense, mode: .stillToPay).amount == 0)
        #expect(reopened.header(.expense, mode: .billedSoFar).amount == 45_000)
        #expect(history.entries.first { $0.isUpcoming }?.date == Fixture.day("2026-12-28"))
        #expect(history.entries.filter { !$0.isUpcoming }.count == 11)
    }
    
    @Test func renamingAndRecategorisingKeepsPaidAmountsAndOldPrices() throws {
        let usage = try Usage()
        var payment = try usage.payment("Spotify", 500, first: "2026-01-15")
        payment.setPaidAmount(450, on: Fixture.day("2026-08-15"))
        payment.rememberPrice(400, until: Fixture.day("2026-04-01"))
        try usage.payments.save(payment)
        try usage.payments.setPaidAmount(450, on: Fixture.day("2026-08-15"), of: payment.id)
        
        var draft = try #require(usage.payments.payment(id: payment.id))
        let initial = draft
        draft.name = "Spotify Family"
        draft.categoryID = usage.categories.categories(of: .subscription).last?.id
        draft.reminder = .threeDays
        try usage.payments.save(editor.edited(draft, amount: draft.amount, from: initial))
        
        let reopened = try usage.reopened()
        let stored = try #require(reopened.payments.payment(id: payment.id))
        
        #expect(stored.name == "Spotify Family")
        #expect(stored.paidAmounts == payment.paidAmounts)
        #expect(stored.pastPrices == payment.pastPrices)
        #expect(try reopened.paymentHistory(payment.id).totalSpent == 5_150)
    }
    
    @Test func movingTheFirstDateCarriesPaidAmountsAlong() throws {
        let usage = try Usage()
        let payment = try usage.payment("Телефон", 600, kind: .expense, first: "2026-01-15")
        try usage.payments.setPaidAmount(650, on: Fixture.day("2026-09-15"), of: payment.id)
        try usage.payments.setPaidAmount(700, on: Fixture.day("2026-10-15"), of: payment.id)
        
        var draft = try #require(usage.payments.payment(id: payment.id))
        let initial = draft
        draft.firstBillDate = Fixture.day("2026-01-17")
        try usage.payments.save(editor.edited(draft, amount: draft.amount, from: initial))
        
        let history = try usage.reopened().paymentHistory(payment.id)
        
        #expect(history.entries.first { $0.date == Fixture.day("2026-09-17") }?.amount == 650)
        #expect(history.entries.first { $0.date == Fixture.day("2026-10-17") }?.amount == 700)
        #expect(history.totalSpent == 6_750)
    }
    
    @Test func switchingToQuarterlyAndBackLosesNoPaidAmount() throws {
        let usage = try Usage()
        let payment = try usage.payment("Страховка", 1_000, kind: .expense, first: "2026-01-15")
        
        for (day, amount) in [("2026-09-15", Decimal(1_100)), ("2026-10-15", 1_200), ("2026-11-15", 1_300)] {
            try usage.payments.setPaidAmount(amount, on: Fixture.day(day), of: payment.id)
        }
        
        let monthly = try #require(usage.payments.payment(id: payment.id))
        var quarterly = monthly
        quarterly.cycle = .quarterly
        try usage.payments.save(editor.edited(quarterly, amount: quarterly.amount, from: monthly))
        
        let afterQuarterly = try #require(try usage.reopened().payments.payment(id: payment.id))
        
        #expect(afterQuarterly.paidAmounts.count == 3)
        #expect(try usage.reopened().paymentHistory(payment.id).entries.first { $0.date == Fixture.day("2026-10-15") }?.amount == 1_200)
        
        var back = afterQuarterly
        back.cycle = .monthly
        try usage.payments.save(editor.edited(back, amount: back.amount, from: afterQuarterly))
        
        let history = try usage.reopened().paymentHistory(payment.id)
        
        #expect(history.entries.first { $0.date == Fixture.day("2026-09-15") }?.amount == 1_100)
        #expect(history.entries.first { $0.date == Fixture.day("2026-10-15") }?.amount == 1_200)
        #expect(history.entries.first { $0.date == Fixture.day("2026-11-15") }?.amount == 1_300)
    }
    
    @Test func changingCurrencyStartsTheHistoryInTheNewCurrencyAsTheDialogWarns() throws {
        let usage = try Usage()
        var payment = try usage.payment("iCloud", 299, first: "2026-01-15")
        payment.rememberPrice(199, until: Fixture.day("2026-03-01"))
        try usage.payments.save(payment)
        try usage.payments.setPaidAmount(349, on: Fixture.day("2026-10-15"), of: payment.id)
        #expect(try #require(usage.payments.payment(id: payment.id)).paidAmounts.count == 1)
        
        var draft = try #require(usage.payments.payment(id: payment.id))
        let initial = draft
        draft.currencyCode = "USD"
        try usage.payments.save(editor.edited(draft, amount: Decimal(string: "2.99"), from: initial))
        
        let reopened = try usage.reopened()
        let stored = try #require(reopened.payments.payment(id: payment.id))
        
        #expect(stored.paidAmounts.isEmpty)
        #expect(stored.pastPrices.isEmpty)
        #expect(try reopened.paymentHistory(payment.id).entries.allSatisfy { $0.amount == Decimal(string: "2.99") })
        #expect(reopened.header(.subscription).amount == Decimal(string: "269.1"))
    }
    
    @Test func pauseSkipsOnlyTheMonthsItCovers() throws {
        let usage = try Usage()
        var payment = try usage.payment("Спортзал", 3_000, kind: .expense, first: "2026-01-10")
        payment.togglePause(today: Fixture.day("2026-06-01"))
        try usage.payments.save(payment)
        
        #expect(usage.header(.expense, today: Fixture.day("2026-07-15")).amount == 0)
        #expect(usage.payments.payment(id: payment.id)?.isArchived == true)
        
        var resumed = try #require(usage.payments.payment(id: payment.id))
        resumed.togglePause(today: Fixture.day("2026-09-01"))
        try usage.payments.save(resumed)
        
        let reopened = try usage.reopened()
        let stored = try #require(reopened.payments.payment(id: payment.id))
        let past = try reopened.paymentHistory(payment.id).entries.filter { !$0.isUpcoming }.map(\.date)
        
        #expect(!stored.isArchived)
        #expect(stored.pauses == [PausePeriod(start: Fixture.day("2026-06-01"), end: Fixture.day("2026-09-01"))])
        #expect(past.count == 8)
        #expect(Fixture.days("2026-06-10", "2026-07-10", "2026-08-10").allSatisfy { !past.contains($0) })
        #expect(try #require(reopened.month("2026-07-15")).outgoing.amount == 0)
        #expect(try #require(reopened.month("2026-09-15")).outgoing.amount == 3_000)
        #expect(reopened.header(.expense).amount == 3_000)
    }
    
    @Test func pauseOnADueDayStartsTheNextDayAndKeepsThatCharge() throws {
        let usage = try Usage()
        let payment = try usage.payment("Аренда", 45_000, kind: .expense, first: "2026-01-28")
        try usage.payments.setPaidAmount(46_000, on: today, of: payment.id)
        
        var paused = try #require(usage.payments.payment(id: payment.id))
        paused.togglePause(today: Fixture.moment("2026-11-28", 15), from: Fixture.day("2026-11-29"))
        try usage.payments.save(paused)
        
        let reopened = try usage.reopened()
        let stored = try #require(reopened.payments.payment(id: payment.id))
        let history = try reopened.paymentHistory(payment.id)
        let later = try reopened.paymentHistory(payment.id, today: Fixture.day("2027-01-10"))
        
        #expect(stored.isArchived)
        #expect(stored.pauses == [PausePeriod(start: Fixture.day("2026-11-29"))])
        #expect(stored.paidAmounts == ["2026-11-28": 46_000])
        #expect(RecurrenceCalculator(calendar: Fixture.calendar).latestDueDate(for: stored, today: today) == today)
        #expect(history.entries.first?.date == today)
        #expect(history.entries.first?.amount == 46_000)
        #expect(history.totalSpent == Decimal(45_000 * 10 + 46_000))
        #expect(later.entries.first?.date == today)
        #expect(later.totalSpent == history.totalSpent)
        #expect(try #require(reopened.month("2026-11-15")).outgoing.amount == 46_000)
    }
    
    @Test func pausingAndResumingOnTheSameDueDayLeavesNoPause() throws {
        let usage = try Usage()
        let payment = try usage.payment("Netflix", 799, first: "2026-01-28")
        
        var paused = try #require(usage.payments.payment(id: payment.id))
        paused.togglePause(today: Fixture.moment("2026-11-28", 10), from: Fixture.day("2026-11-29"))
        try usage.payments.save(paused)
        
        var resumed = try #require(usage.payments.payment(id: payment.id))
        resumed.togglePause(today: Fixture.moment("2026-11-28", 11))
        try usage.payments.save(resumed)
        
        let reopened = try usage.reopened()
        let stored = try #require(reopened.payments.payment(id: payment.id))
        
        #expect(!stored.isArchived)
        #expect(stored.pauses.isEmpty)
        #expect(try reopened.paymentHistory(payment.id).entries.first { $0.isUpcoming }?.date == today)
        #expect(reopened.header(.subscription, mode: .stillToPay).amount == 799)
    }
    
    @Test func incomePlanPausedOnItsPlanDayStillSkipsThatDay() throws {
        let usage = try Usage()
        let salary = Fixture.plan(amount: 90_000, first: "2026-10-28")
        try usage.planService.save(salary)
        try usage.planService.togglePause(of: salary.id, today: Fixture.moment("2026-11-28", 15))
        
        let stored = try #require(try usage.reopened().plans.plan(id: salary.id))
        let dates = RecurrenceCalculator(calendar: Fixture.calendar).dueDates(for: stored, from: Fixture.day("2026-10-01"), until: Fixture.day("2027-01-01"))
        
        #expect(stored.isArchived)
        #expect(stored.pauses == [PausePeriod(start: today)])
        #expect(dates == Fixture.days("2026-10-28"))
    }
    
    @Test func endDateStopsChargesButKeepsTheirHistory() throws {
        let usage = try Usage()
        let payment = try usage.payment("Курс", 2_000, kind: .expense, first: "2026-01-10", last: "2026-06-10")
        
        let reopened = try usage.reopened()
        let history = try reopened.paymentHistory(payment.id)
        
        #expect(history.entries.count == 6)
        #expect(history.entries.allSatisfy { !$0.isUpcoming })
        #expect(history.totalSpent == 12_000)
        #expect(try #require(reopened.month("2026-06-15")).outgoing.amount == 2_000)
        #expect(try #require(reopened.month("2026-07-15")).outgoing.amount == 0)
        #expect(reopened.header(.expense).amount == 0)
    }
    
    @Test func endDateBeforeTheStartIsMovedToTheStart() {
        let draft = Fixture.payment(first: "2026-05-10", last: "2026-03-01")
        
        #expect(editor.edited(draft, amount: 100, from: draft).lastBillDate == Fixture.day("2026-05-10"))
    }
    
    @Test func deletingAPaymentLeavesTheOthersUntouched() throws {
        let usage = try Usage()
        usage.purchases.testTier = .premium
        let netflix = try usage.payment("Netflix", 799, first: "2026-01-15", minutesAgo: 3)
        let spotify = try usage.payment("Spotify", 299, first: "2026-02-01", minutesAgo: 2)
        _ = try usage.payment("Аренда", 45_000, kind: .expense, first: "2026-01-01", minutesAgo: 1)
        try usage.payments.delete(spotify)
        
        let reopened = try usage.reopened()
        
        #expect(reopened.payments.payments.map(\.name).sorted() == ["Netflix", "Аренда"])
        #expect(reopened.header(.subscription).amount == 799)
        #expect(try #require(reopened.month("2026-11-15")).outgoing.amount == 45_799)
        #expect(try reopened.paymentHistory(netflix.id).entries.filter { !$0.isUpcoming }.count == 11)
    }
    
    @Test func deletingACategoryKeepsItsPayments() async throws {
        let usage = try Usage()
        let category = try #require(usage.categories.categories(of: .subscription).first)
        var payment = Fixture.payment(name: "YouTube", amount: 400, first: "2026-03-05")
        payment.categoryID = category.id
        try usage.payments.save(payment)
        try await usage.categories.delete(category)
        
        let reopened = try usage.reopened()
        let stored = try #require(reopened.payments.payment(id: payment.id))
        
        #expect(stored.categoryID == nil)
        #expect(stored.amount == 400)
        #expect(reopened.categories.category(of: stored) == nil)
        #expect(reopened.header(.subscription).amount == 400)
    }
    
    @Test func manualOrderSurvivesARelaunch() throws {
        let usage = try Usage()
        let first = try usage.payment("A", 100, first: "2026-01-01", minutesAgo: 3)
        let second = try usage.payment("B", 200, first: "2026-01-02", minutesAgo: 2)
        let third = try usage.payment("C", 300, first: "2026-01-03", minutesAgo: 1)
        
        usage.purchases.testTier = .premium
        try usage.payments.reorder([third.id, first.id, second.id])
        let relaunched = try usage.reopened()
        #expect(relaunched.payments.payments.sorted { $0.sortOrder < $1.sortOrder }.map(\.name) == ["C", "A", "B"])
        usage.purchases.testTier = nil
        
        try usage.payments.reorder([second.id, first.id])
        let reopened = try usage.reopened()
        
        #expect(reopened.payments.payments.sorted { $0.sortOrder < $1.sortOrder }.map(\.name) == ["B", "A"])
        #expect(reopened.payments.lockedPayments.map(\.name) == ["C"])
    }
    
    @Test func paymentWithoutAmountAddsNothing() throws {
        let usage = try Usage()
        _ = try usage.payment("Netflix", 799, first: "2026-01-15", minutesAgo: 2)
        var unknown = Fixture.payment(name: "Мобильный", amount: nil, first: "2026-02-20")
        unknown.createdAt = Fixture.day("2026-01-02")
        try usage.payments.save(unknown)
        
        let reopened = try usage.reopened()
        let header = reopened.header(.subscription)
        let history = try reopened.paymentHistory(unknown.id)
        
        #expect(header.amount == 799)
        #expect(history.totalSpent == nil)
        #expect(try #require(reopened.month("2026-11-15")).outgoing.amount == 799)
    }
}
