//
//  IncomePlanDetailTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
struct IncomePlanDetailTests {
    private var days: DayFormatter {
        Formatters.current.day
    }
    
    @Test func theOverduePaydayIsMarkedAndTheNextOneIsAhead() throws {
        let usage = try Usage()
        let salary = Fixture.plan()
        try usage.plans.save(salary)
        
        usage.run {
            let screen = IncomePlanDetailViewModel(plan: salary)
            
            #expect(screen.history.map(\.status) == [.expected, .expected, .missed, .missed])
            #expect(screen.history.map { screen.isOverdue($0) } == [false, true, false, false])
            #expect(screen.pendingDateText == days.string(Fixture.day("2026-11-05")))
            #expect(screen.nextDateText == days.string(Fixture.day("2026-12-05")))
            
            screen.receivePending()
            
            #expect(usage.router.spendForm?.id == .receipt(plan: salary.id, day: "2026-11-05"))
            #expect(usage.router.spendForm?.day == Usage.today)
        }
    }
    
    @Test func aReceivedDayOpensItsIncomeAndAMissedOneAFormForThatDay() throws {
        let usage = try Usage()
        let salary = Fixture.plan()
        try usage.plans.save(salary)
        let receipt = try usage.receive(salary, planned: "2026-11-05")
        
        try usage.run {
            let screen = IncomePlanDetailViewModel(plan: salary)
            #expect(screen.pendingDateText == nil)
            
            screen.open(try #require(screen.history.first { $0.status == .received }))
            #expect(screen.spendActions.spendToShow?.id == receipt.id)
            #expect(usage.router.spendForm == nil)
            
            screen.open(try #require(screen.history.last))
            #expect(usage.router.spendForm?.id == .receipt(plan: salary.id, day: "2026-09-05"))
        }
    }
    
    @Test func onlyASkippedDayIsRestoredAndThenWaitsAgain() throws {
        let usage = try Usage()
        let salary = Fixture.plan(skipped: ["2026-11-05"])
        try usage.plans.save(salary)
        
        usage.run {
            let screen = IncomePlanDetailViewModel(plan: salary)
            let history = screen.history
            
            #expect(history.map { screen.canRestore($0) } == [false, true, false, false])
            #expect(screen.pendingDateText == nil)
            
            screen.restore(history[1])
            
            #expect(screen.pendingDateText == days.string(Fixture.day("2026-11-05")))
            #expect(screen.history.allSatisfy { !screen.canRestore($0) })
        }
    }
    
    @Test func theRuleShowsOnlyGoalsThatAreOpen() throws {
        let usage = try Usage.premium()
        let trip = try usage.goal("Отпуск", minutesAgo: 3)
        let car = try usage.goal("Машина", minutesAgo: 2)
        let old = try usage.goal("Телефон", completed: "2026-10-01", minutesAgo: 1)
        var salary = Fixture.plan()
        salary.goalSplits = [trip.id: 1_000, car.id: 900, old.id: 300]
        try usage.plans.save(salary)
        let screen = usage.run { IncomePlanDetailViewModel(plan: salary) }
        let amounts = [Decimal(1_000), 900].map { Formatters.current.money.trimmedStrings($0, code: "RUB") }
        
        #expect(screen.goalSplits.map(\.goal.id) == [trip.id, car.id])
        #expect(screen.goalSplits.map(\.amount) == amounts)
        
        usage.purchases.testTier = .free
        
        #expect(screen.goalSplits.map(\.goal.id) == [trip.id])
    }
}
