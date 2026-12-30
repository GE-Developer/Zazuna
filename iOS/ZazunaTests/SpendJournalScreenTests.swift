//
//  SpendJournalScreenTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
struct SpendJournalScreenTests {
    private let october = Fixture.day("2026-10-01")
    private let november = Fixture.day("2026-11-01")
    
    private var money: MoneyFormatter {
        Formatters.current.money
    }
    
    @Test func theChosenMonthShowsItsOwnDaysAndSum() throws {
        let usage = try Usage()
        _ = try usage.spend(300, on: "2026-11-03")
        _ = try usage.spend(500, on: "2026-11-20")
        _ = try usage.spend(10, on: "2026-11-20", code: "USD")
        _ = try usage.spend(700, on: "2026-10-10")
        let journal = usage.run { SpendJournalViewModel() }
        
        #expect(journal.months == [november, october])
        #expect(journal.days.map(\.id) == ["2026-11-20", "2026-11-03"])
        #expect(journal.days.map(\.total) == [
            money.trimmedStrings(Decimal(1_400), code: "RUB"),
            money.trimmedStrings(Decimal(300), code: "RUB")
        ])
        #expect(journal.header.amount == money.strings(Decimal(1_700), code: "RUB"))
        #expect(journal.isSelected(november))
        
        journal.select(october)
        
        #expect(journal.days.map(\.id) == ["2026-10-10"])
        #expect(journal.header.amount == money.strings(Decimal(700), code: "RUB"))
        #expect(journal.header.title == Formatters.current.dates.monthTitle(october, today: Usage.now))
        #expect(journal.isSelected(october))
        #expect(!journal.isSelected(november))
    }
    
    @Test func incomesOfAPlanStayOutOfTheOneTimeJournal() throws {
        let usage = try Usage()
        let salary = Fixture.plan("Зарплата", first: "2026-09-05")
        try usage.plans.save(salary)
        try usage.incomes.save(Fixture.record(.income, 5_000, on: "2026-11-12", note: "Кэшбэк"))
        try usage.incomes.save(Fixture.record(.income, 90_000, on: "2026-11-05", plan: salary, planDay: "2026-11-05"))
        let journal = usage.run { SpendJournalViewModel(kind: .income) }
        
        #expect(journal.days.flatMap(\.items).map(\.spend.note) == ["Кэшбэк"])
        #expect(journal.header.amount == money.strings(Decimal(5_000), code: "RUB"))
    }
    
    @Test func theLastSavedOneTimeRecordOpensItsMonth() throws {
        let usage = try Usage()
        let salary = Fixture.plan("Зарплата", first: "2026-09-05")
        try usage.plans.save(salary)
        let journal = usage.run { SpendJournalViewModel(kind: .income) }
        
        try usage.incomes.save(Fixture.record(.income, 5_000, on: "2026-10-12"))
        journal.showLastSaved()
        
        #expect(journal.month == october)
        
        try usage.incomes.save(Fixture.record(.income, 90_000, on: "2026-11-05", plan: salary, planDay: "2026-11-05"))
        journal.showLastSaved()
        
        #expect(journal.month == october)
    }
    
    @Test func aChosenCategoryNarrowsTheDaysAndTheSum() throws {
        let usage = try Usage()
        let groceries = try #require(usage.categories.category(for: .groceries))
        let dining = try #require(usage.categories.category(for: .dining))
        try usage.spends.save(Fixture.record(.spending, 300, on: "2026-11-03", categoryID: groceries.id))
        try usage.spends.save(Fixture.record(.spending, 500, on: "2026-11-04", categoryID: dining.id))
        let journal = usage.run { SpendJournalViewModel() }
        
        journal.focus.id = groceries.id.uuidString
        
        #expect(journal.days.map(\.id) == ["2026-11-03"])
        #expect(journal.header.amount == money.strings(Decimal(300), code: "RUB"))
        #expect(journal.header.shares.map(\.amount) == [500, 300])
        
        try usage.spends.save(Fixture.record(.spending, 200, on: "2026-11-05", categoryID: groceries.id))
        journal.revealLastAdded()
        
        #expect(journal.focus.id == groceries.id.uuidString)
        
        try usage.spends.save(Fixture.record(.spending, 100, on: "2026-11-06", categoryID: dining.id))
        journal.revealLastAdded()
        
        #expect(journal.focus.id == nil)
        #expect(journal.header.amount == money.strings(Decimal(1_100), code: "RUB"))
    }
    
    @Test func comparisonNeedsAnEarlierMonthAndPremium() throws {
        let usage = try Usage()
        let journal = usage.run { SpendJournalViewModel() }
        let incomes = usage.run { SpendJournalViewModel(kind: .income) }
        
        #expect(!journal.canCompare)
        
        _ = try usage.spend(700, on: "2026-10-10")
        
        #expect(journal.canCompare)
        #expect(!incomes.canCompare)
        
        journal.showMonths()
        journal.compare()
        
        #expect(journal.paywall == .compare)
        #expect(!journal.isShowingComparison)
        #expect(journal.isShowingMonths)
        
        journal.paywall = nil
        usage.purchases.testTier = .premium
        journal.compare()
        
        #expect(journal.paywall == nil)
        #expect(journal.isShowingComparison)
        #expect(!journal.isShowingMonths)
    }
    
    @Test func aNewMonthMovesTheCurrentMonthButNotAChosenOne() throws {
        let usage = try Usage()
        let evening = Fixture.moment("2026-11-30", 23)
        let current = usage.run(at: evening) { SpendJournalViewModel() }
        let chosen = usage.run(at: evening) { SpendJournalViewModel() }
        chosen.month = october
        
        usage.run(at: Fixture.moment("2026-12-01", 9)) {
            current.refreshToday()
            chosen.refreshToday()
        }
        
        #expect(current.month == Fixture.day("2026-12-01"))
        #expect(chosen.month == october)
        #expect(chosen.months == [Fixture.day("2026-12-01"), october])
    }
}
