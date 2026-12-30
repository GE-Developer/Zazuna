//
//  PlanActionsTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import SQLite3
import Testing

@MainActor
struct PlanActionsTests {
    @Test func pauseSkipAndRestoreLeaveADeletedPlanDeleted() throws {
        let usage = try Usage()
        let salary = try plan(in: usage)
        let payday = ExpectedIncome(plan: salary, date: Fixture.day("2026-11-05"))
        let actions = usage.run { IncomePlanActions() }
        try usage.plans.delete(salary)
        var saves = 0
        usage.stack.onLocalChange { saves += 1 }
        
        usage.run {
            actions.toggleActivity(of: salary)
            actions.skip(payday)
            actions.restore(payday)
        }
        
        let reopened = try usage.reopened()
        
        #expect(saves == 0)
        #expect(!actions.changes.isShowingError)
        #expect(usage.plans.plans.isEmpty)
        #expect(reopened.plans.plans.isEmpty)
    }
    
    @Test func aPauseByIDGoesThereAndBackAndSkipsWhatIsGone() throws {
        let usage = try Usage()
        let salary = try plan(in: usage)
        let netflix = try usage.payment("Netflix", 799, first: "2026-10-05")
        let toggle: (UUID) throws -> Void = { id in
            try usage.run {
                try PaymentActions().togglePause(of: id, today: Usage.now)
                try IncomePlanActions().togglePause(of: id, today: Usage.now)
            }
        }
        let isPaused = { [usage.payments.payment(id: netflix.id)?.isArchived, usage.plans.plan(id: salary.id)?.isArchived] }
        
        try toggle(netflix.id)
        #expect(isPaused() == [true, false])
        try toggle(salary.id)
        #expect(isPaused() == [true, true])
        try toggle(netflix.id)
        #expect(isPaused() == [false, true])
        try toggle(UUID())
        #expect(isPaused() == [false, true])
    }
    
    @Test func planDeletedByAPullIsNotBroughtBackFromTheScreensCopy() throws {
        let usage = try Usage()
        let salary = try plan(in: usage)
        let payday = ExpectedIncome(plan: salary, date: Fixture.day("2026-11-05"))
        let actions = usage.run { IncomePlanActions() }
        let entity = try #require(try usage.stack.first(IncomePlanEntity.self, id: salary.id))
        usage.stack.context.delete(entity)
        try usage.stack.save(mode: .untracked)
        
        usage.run {
            actions.toggleActivity(of: salary)
            actions.skip(payday)
            actions.restore(payday)
        }
        
        #expect(try usage.stack.first(IncomePlanEntity.self, id: salary.id) == nil)
    }
    
    @Test func everyTimeRuleIsSavedWithTheIncomeInOneSave() throws {
        let usage = try Usage()
        let car = try goal(in: usage)
        let salary = try plan(in: usage)
        let income = receipt(of: salary)
        let shares = [GoalShare(goalID: car.id, amount: 10_000)]
        let actions = usage.run { SpendActions() }
        var saves = 0
        usage.stack.onLocalChange { saves += 1 }
        
        let isSaved = usage.run { actions.save(income: income, shares: shares, rule: [car.id: 10_000]) }
        let reopened = try usage.reopened()
        
        #expect(isSaved)
        #expect(saves == 1)
        #expect(reopened.incomes.spend(id: income.id)?.amount == 150_000)
        #expect(reopened.moves.parts(ofIncome: income.id).map { $0.amount } == [10_000])
        #expect(try #require(reopened.plans.plan(id: salary.id)).goalSplits == [car.id: 10_000])
    }
    
    @Test func failedRuleWriteSavesNeitherTheIncomeNorTheRule() throws {
        let usage = try Usage()
        let car = try goal(in: usage)
        let salary = try plan(in: usage)
        let income = receipt(of: salary)
        let shares = [GoalShare(goalID: car.id, amount: 10_000)]
        let actions = usage.run { SpendActions() }
        try failRuleWrites(in: usage)
        
        let isSaved = usage.run { actions.save(income: income, shares: shares, rule: [car.id: 10_000]) }
        let reopened = try usage.reopened()
        
        #expect(!isSaved)
        #expect(actions.changes.isShowingError)
        #expect(usage.incomes.allSpends().isEmpty)
        #expect(reopened.incomes.allSpends().isEmpty)
        #expect(try reopened.stack.count(of: GoalMoveEntity.self) == 0)
        #expect(try #require(reopened.plans.plan(id: salary.id)).goalSplits.isEmpty)
    }
    
    private func plan(in usage: Usage) throws -> IncomePlan {
        let plan = Fixture.plan("Зарплата", amount: 150_000, first: "2026-09-05")
        try usage.plans.save(plan)
        return plan
    }
    
    private func goal(in usage: Usage) throws -> Goal {
        let goal = Goal(name: "Машина", currencyCode: "RUB", target: 1_000_000)
        try usage.goals.save(goal)
        return goal
    }
    
    private func receipt(of plan: IncomePlan) -> Spend {
        Fixture.record(.income, 150_000, on: "2026-11-05", plan: plan, planDay: "2026-11-05", planAmount: 150_000)
    }
    
    private func failRuleWrites(in usage: Usage) throws {
        let trigger = """
            CREATE TRIGGER failRuleWrites BEFORE UPDATE ON ZINCOMEPLANENTITY
            WHEN NEW.ZGOALSPLITS IS NOT OLD.ZGOALSPLITS
            BEGIN SELECT json('rule write failed'); END
            """
        var database: OpaquePointer?
        defer { sqlite3_close(database) }
        
        let opened = sqlite3_open(usage.url.path(percentEncoded: false), &database)
        try #require(opened == SQLITE_OK)
        
        let created = sqlite3_exec(database, trigger, nil, nil, nil)
        try #require(created == SQLITE_OK)
    }
}
