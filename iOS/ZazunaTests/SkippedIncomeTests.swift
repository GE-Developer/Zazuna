//
//  SkippedIncomeTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
struct SkippedIncomeTests {
    private let stack = memoryStack()
    private let today = Fixture.day("2026-11-27")
    private let schedule = IncomeScheduleCalculator(calendar: Fixture.calendar)
    
    @Test func skippedIncomeComesBackToExpected() throws {
        let incomes = SpendStore(stack: stack, kind: .income)
        let plans = IncomePlanStore(stack: stack, incomes: incomes)
        let service = IncomePlanService(plans: plans, incomes: incomes, calendar: Fixture.calendar) { $0 }
        try plans.save(Fixture.plan(first: "2026-11-05"))
        let expectation = try #require(schedule.expected(of: plans.plans, received: [], today: today).first)
        
        try service.skip(expectation)
        #expect(schedule.expected(of: plans.plans, received: [], today: today).isEmpty)
        
        try service.restore(expectation)
        #expect(schedule.expected(of: plans.plans, received: [], today: today).map(\.day) == ["2026-11-05"])
        #expect(plans.plans.first?.skippedDays.isEmpty == true)
    }
    
    @Test func restoringADayThatWasNotSkippedChangesNothing() {
        var plan = Fixture.plan(first: "2026-11-05", skipped: ["2026-10-05"])
        plan.restore(Fixture.day("2026-11-05"))
        
        #expect(plan.skippedDays == ["2026-10-05"])
    }
}
