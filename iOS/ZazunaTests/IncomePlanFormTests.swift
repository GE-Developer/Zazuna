//
//  IncomePlanFormTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
struct IncomePlanFormTests {
    @Test func theChosenGoalFollowsTheSumUpToWhatItStillNeeds() throws {
        let usage = try Usage()
        let car = try usage.goal("Машина", target: 50_000, saved: 30_000)
        
        usage.run {
            let form = IncomePlanFormViewModel(plan: Fixture.plan(amount: nil))
            form.selectGoal(car)
            
            #expect(form.split.isSelected(car.id))
            #expect(form.split.allocated == Decimal(0))
            
            form.amount.fill(90_000)
            form.rebalanceSplit()
            #expect(form.split.allocated == Decimal(20_000))
            
            form.amount.fill(15_000)
            form.rebalanceSplit()
            #expect(form.split.allocated == Decimal(15_000))
            #expect(form.canSave)
            
            form.selectGoal(car)
            #expect(form.split.isEmpty)
        }
    }
    
    @Test func aRuleLargerThanTheSumBlocksSavingUntilTheSumVaries() throws {
        let usage = try Usage()
        let car = try usage.goal("Машина")
        var plan = Fixture.plan()
        plan.goalSplits = [car.id: 4_000]
        try usage.plans.save(plan)
        
        usage.run {
            let form = IncomePlanFormViewModel(plan: plan)
            form.amount.fill(3_000)
            form.rebalanceSplit()
            
            #expect(form.isSplitOver)
            #expect(!form.save())
            #expect(usage.plans.plan(id: plan.id)?.amount == Decimal(90_000))
            
            form.amount.text = form.amount.zero
            
            #expect(!form.isSplitOver)
            #expect(form.save())
        }
        
        let stored = try #require(usage.plans.plan(id: plan.id))
        #expect(stored.amount == nil)
        #expect(stored.goalSplits == [car.id: 4_000])
    }
    
    @Test func savingKeepsTheShareOfALockedGoalAndTrimsTheName() throws {
        let usage = try Usage.premium()
        let trip = try usage.goal("Отпуск", minutesAgo: 2)
        let car = try usage.goal("Машина", minutesAgo: 1)
        var plan = Fixture.plan()
        plan.goalSplits = [trip.id: 1_000, car.id: 900]
        try usage.plans.save(plan)
        usage.purchases.testTier = .free
        
        usage.run {
            let form = IncomePlanFormViewModel(plan: plan)
            #expect(form.splitGoals.map(\.id) == [trip.id])
            #expect(form.split.shares == [GoalShare(goalID: trip.id, amount: 1_000)])
            
            form.plan.name = "   "
            #expect(!form.canSave)
            
            form.plan.name = " Аванс "
            form.selectGoal(trip)
            #expect(form.save())
        }
        
        let stored = try #require(usage.plans.plan(id: plan.id))
        #expect(stored.name == "Аванс")
        #expect(stored.goalSplits == [car.id: 900])
    }
}
