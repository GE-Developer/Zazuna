//
//  IncomeScreenTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
struct IncomeScreenTests {
    private var money: MoneyFormatter {
        Formatters.current.money
    }
    
    // MARK: - Regular income
    
    @Test func plansAreSplitIntoExpectedLaterAndPaused() throws {
        let usage = try Usage()
        let advance = Fixture.plan("Аванс", amount: 40_000, first: "2026-10-20")
        let plans = [
            Fixture.plan("Зарплата", amount: 90_000, first: "2026-09-05"),
            advance,
            Fixture.plan("Квартира", amount: 30_000, first: "2026-12-10"),
            Fixture.plan("Вклад", amount: 5_000, first: "2026-12-10"),
            Fixture.plan("Кэшбэк", amount: 1_000, first: "2026-11-20", paused: "2026-11-01")
        ]
        try plans.forEach { try usage.plans.save($0) }
        _ = try usage.receive(advance, planned: "2026-11-20")
        
        usage.run {
            let screen = IncomeViewModel()
            let expected = screen.expectedItems
            
            #expect(expected.map(\.title) == ["Зарплата"])
            #expect(screen.laterItems(after: expected).map(\.plan.name) == ["Вклад", "Квартира", "Аванс"])
            #expect(screen.pausedItems.map(\.plan.name) == ["Кэшбэк"])
            #expect(screen.header?.amount == money.strings(165_000, code: "RUB"))
        }
    }
    
    @Test func aNewMonthBringsItsPaydaysToAnOpenScreen() throws {
        let usage = try Usage()
        let salary = Fixture.plan()
        try usage.plans.save(salary)
        _ = try usage.receive(salary, planned: "2026-11-05")
        let screen = usage.run { IncomeViewModel() }
        
        #expect(screen.expectedItems.isEmpty)
        
        usage.run(at: Fixture.moment("2026-12-01", 8)) { screen.refreshToday() }
        
        #expect(screen.expectedItems.map(\.expectation.date) == [Fixture.day("2026-12-05")])
        #expect(screen.journal.month == Fixture.day("2026-12-01"))
    }
    
    @Test func onlyANewActivePlanHiddenByTheFocusClearsIt() throws {
        let usage = try Usage()
        let categories = usage.categories.categories(of: .income)
        try usage.plans.save(plan("Зарплата", category: categories[0]))
        try usage.plans.save(plan("Аренда", category: categories[1]))
        let chosen = categories[0].id.uuidString
        let screen = usage.run { IncomeViewModel() }
        screen.focus.id = chosen
        
        #expect(screen.header?.amount == money.strings(90_000, code: "RUB"))
        
        var paused = plan("Кэшбэк", category: categories[1])
        paused.isArchived = true
        try usage.plans.save(paused)
        screen.revealLastAddedPlan()
        #expect(screen.focus.id == chosen)
        
        try usage.plans.save(plan("Премия", category: categories[0]))
        screen.revealLastAddedPlan()
        #expect(screen.focus.id == chosen)
        
        try usage.plans.save(plan("Вклад", category: categories[1]))
        screen.revealLastAddedPlan()
        #expect(screen.focus.id == nil)
    }
    
    // MARK: - Segments
    
    @Test func theSumOnTopBelongsToTheOpenSegment() throws {
        let usage = try Usage.premium()
        let screen = usage.run { IncomeViewModel() }
        
        #expect(IncomeSegment.allCases.allSatisfy { shownAmount(of: $0, on: screen) == nil })
        
        try usage.plans.save(Fixture.plan(amount: 90_000))
        _ = try usage.spend(5_000, on: "2026-11-20", kind: .income)
        _ = try usage.goal("Машина", saved: 700, completed: "2026-11-02")
        
        #expect(shownAmount(of: .recurring, on: screen) == money.strings(90_000, code: "RUB"))
        #expect(shownAmount(of: .oneTime, on: screen) == money.strings(5_000, code: "RUB"))
        #expect(shownAmount(of: .goals, on: screen) == nil)
        
        _ = try usage.goal("Отпуск", saved: 1_000)
        
        #expect(shownAmount(of: .goals, on: screen) == money.roundedStrings(1_000, code: "RUB"))
    }
    
    @Test func aSearchMovesToASegmentThatHasOneAndTheFocusNever() throws {
        let usage = try Usage()
        try usage.plans.save(Fixture.plan())
        _ = try usage.spend(5_000, on: "2026-11-20", note: "Подарок", kind: .income)
        let screen = usage.run { IncomeViewModel() }
        screen.search.text = "Подарок"
        screen.focus.id = "chosen"
        
        #expect(screen.hasNoResults)
        #expect(screen.header == nil)
        #expect(screen.journalQuery.isEmpty)
        
        screen.segment = .oneTime
        screen.segmentChanged()
        
        #expect(screen.journalQuery == "Подарок")
        #expect(screen.focus.id == nil)
        
        screen.segment = .goals
        screen.segmentChanged()
        
        #expect(!screen.search.isActive)
    }
    
    // MARK: - Helpers
    
    private func plan(_ name: String, category: PaymentCategory) -> IncomePlan {
        var plan = Fixture.plan(name)
        plan.categoryID = category.id
        return plan
    }
    
    private func shownAmount(of segment: IncomeSegment, on screen: IncomeViewModel) -> MoneyStrings? {
        screen.segment = segment
        return screen.header?.amount
    }
}
