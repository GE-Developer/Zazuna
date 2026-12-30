//
//  GoalFormTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
struct GoalFormTests {
    @Test func aNewGoalIsSavedWithItsStartingAmount() throws {
        let usage = try Usage()
        let form = usage.run { GoalFormViewModel(goal: Goal(currencyCode: "RUB"), saved: 40_000) }
        form.goal.name = " Отпуск "
        form.target.fill(150_000)
        
        #expect(form.isNew)
        #expect(usage.run { form.previewItem.savedAmount } == Decimal(40_000))
        #expect(usage.run { form.save() })
        
        let stored = try #require(usage.goals.activeGoals.first)
        
        #expect(stored.name == "Отпуск")
        #expect(stored.target == Decimal(150_000))
        #expect(usage.moves.moves(of: stored.id).map(\.amount) == [40_000])
    }
    
    @Test func onlyTheNameIsRequiredAndAZeroTargetMeansNone() throws {
        let usage = try Usage()
        let form = usage.run { GoalFormViewModel(goal: Goal(name: "  ", currencyCode: "RUB")) }
        form.target.text = "0"
        
        #expect(!form.canSave)
        #expect(!usage.run { form.save() })
        #expect(!usage.goals.hasGoals)
        
        form.goal.name = "Мечта"
        
        #expect(usage.run { form.save() })
        
        let stored = try #require(usage.goals.activeGoals.first)
        
        #expect(stored.target == nil)
        #expect(usage.moves.moves(of: stored.id).isEmpty)
    }
    
    @Test func theSecondActiveGoalWaitsForPremium() throws {
        let usage = try Usage()
        let trip = try usage.goal("Отпуск", target: 150_000)
        _ = try usage.goal("Часы", completed: "2026-10-01")
        let form = usage.run { GoalFormViewModel(goal: Goal(name: "Машина", currencyCode: "RUB")) }
        let edit = usage.run { GoalFormViewModel(goal: trip) }
        edit.goal.name = "Грузия"
        
        #expect(!usage.run { form.save() })
        #expect(form.paywall == .goalLimit)
        #expect(try usage.stack.count(of: GoalEntity.self) == 2)
        #expect(usage.run { edit.save() })
        #expect(edit.paywall == nil)
        
        usage.purchases.testTier = .premium
        
        #expect(usage.run { form.save() })
        #expect(usage.goals.activeGoals.map(\.name) == ["Грузия", "Машина"])
    }
    
    @Test func theDeadlineStartsAYearAheadAndSetsTheMonthlyPace() throws {
        let usage = try Usage()
        let form = usage.run { GoalFormViewModel(goal: Goal(name: "Отпуск", currencyCode: "RUB", target: 130_000), saved: 10_000) }
        usage.run { form.hasDeadline = true }
        
        #expect(form.goal.deadline == Fixture.day("2027-11-28"))
        #expect(usage.run { form.deadlineSummary } == PaceFormatter().summary(months: 12, monthly: 10_000, code: "RUB"))
        
        form.deadline = Fixture.moment("2027-02-10", 18)
        
        #expect(form.goal.deadline == Fixture.day("2027-02-10"))
        #expect(usage.run { form.deadlineSummary } == PaceFormatter().summary(months: 3, monthly: 40_000, code: "RUB"))
        
        form.hasDeadline = false
        
        #expect(usage.run { form.deadlineSummary } == nil)
    }
    
    @Test func aPastDeadlineCanStayButANewOneStartsToday() throws {
        let usage = try Usage()
        let late = try usage.goal("Отпуск", target: 150_000, deadline: "2026-06-01")
        let edit = usage.run { GoalFormViewModel(goal: late) }
        let new = usage.run { GoalFormViewModel(goal: Goal(currencyCode: "RUB")) }
        
        #expect(usage.run { edit.earliestDeadline } == Fixture.day("2026-06-01"))
        #expect(usage.run { new.earliestDeadline } == Usage.today)
    }
    
    @Test func aStoredGoalPreviewsItsMovesAndClosesWhenItIsDeleted() throws {
        let usage = try Usage()
        let trip = try usage.goal("Отпуск", target: 150_000, saved: 40_000)
        let form = usage.run { GoalFormViewModel(goal: trip, saved: 5_000) }
        
        #expect(!form.isNew)
        #expect(!form.hasChanges)
        #expect(form.initial.value == nil)
        #expect(usage.run { form.previewItem.savedAmount } == Decimal(40_000))
        #expect(!form.isDeleted)
        
        try usage.goals.delete(trip)
        
        #expect(form.isDeleted)
    }
}
