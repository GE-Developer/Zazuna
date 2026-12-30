//
//  GoalSplitChoicesTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
struct GoalSplitChoicesTests {
    @Test func aReachedGoalIsOfferedOnlyWhileItIsChosen() throws {
        let usage = try Usage.premium()
        let trip = try usage.goal("Отпуск", target: 1_000, saved: 1_000, minutesAgo: 2)
        let car = try usage.goal("Машина", target: 5_000, minutesAgo: 1)
        
        usage.run {
            let choices = GoalSplitChoices()
            
            #expect(choices.goals(keeping: GoalSplitDraft()).map(\.id) == [car.id])
            #expect(choices.goals(keeping: draft([trip: 100])).map(\.id) == [trip.id, car.id])
        }
    }
    
    @Test func savingARuleKeepsHiddenGoalsAndForgetsFinishedOnes() throws {
        let usage = try Usage.premium()
        let trip = try usage.goal("Отпуск", target: 1_000, saved: 1_000, minutesAgo: 4)
        let car = try usage.goal("Машина", minutesAgo: 3)
        let home = try usage.goal("Дом", minutesAgo: 2)
        let old = try usage.goal("Телефон", completed: "2026-10-01", minutesAgo: 1)
        let stored = [trip.id: Decimal(1_000), car.id: 900, home.id: 700, old.id: 300, UUID(): 200]
        
        usage.run {
            #expect(GoalSplitChoices().rule(draft([car: 2_000]), keeping: stored) == [trip.id: 1_000, car.id: 2_000])
        }
        
        usage.purchases.testTier = .free
        
        usage.run {
            #expect(GoalSplitChoices().rule(draft([:]), keeping: stored) == [trip.id: 1_000, car.id: 900, home.id: 700])
        }
    }
    
    @Test func aRuleWithoutASumIsShownWholeAndWithOneIsCapped() throws {
        let usage = try Usage.premium()
        let trip = try usage.goal("Отпуск", target: 1_000, saved: 1_000, minutesAgo: 3)
        let car = try usage.goal("Машина", target: 5_000, saved: 2_000, minutesAgo: 2)
        let home = try usage.goal("Дом", minutesAgo: 1)
        let rule = [trip.id: Decimal(500), car.id: 4_000, home.id: 4_000]
        
        usage.run {
            let choices = GoalSplitChoices()
            
            #expect(choices.ruleShares(rule, amount: nil, code: "RUB") == [GoalShare(goalID: car.id, amount: 4_000), GoalShare(goalID: home.id, amount: 4_000)])
            #expect(choices.ruleShares(rule, amount: 5_000, code: "RUB") == [GoalShare(goalID: car.id, amount: 3_000), GoalShare(goalID: home.id, amount: 2_000)])
        }
    }
    
    @Test func theHintTellsWhatIsLeftOrOverAndWhatHiddenGoalsHold() throws {
        let usage = try Usage()
        let trip = try usage.goal("Отпуск")
        
        usage.run {
            let choices = GoalSplitChoices()
            let chosen = draft([trip: 100])
            let left = text("Goals.split.left", 400)
            let over = text("Goals.split.over", 400)
            let reserved = text("Goals.split.reserved", 50)
            
            #expect(choices.hint(free: 400, draft: GoalSplitDraft(), code: "RUB") == nil)
            #expect(choices.hint(free: 400, draft: chosen, code: "RUB") == left)
            #expect(choices.hint(free: -400, draft: chosen, reserved: 50, code: "RUB") == over + " " + reserved)
            #expect(choices.hint(free: 400, draft: GoalSplitDraft(), reserved: 50, code: "RUB") == reserved)
            #expect(choices.hint(free: nil, draft: chosen, reserved: 50, code: "RUB") == reserved)
        }
    }
    
    // MARK: - Helpers
    
    private func draft(_ shares: [Goal: Decimal]) -> GoalSplitDraft {
        GoalSplitDraft(shares.map { GoalShare(goalID: $0.key.id, amount: $0.value) })
    }
    
    private func text(_ key: String.LocalizationValue, _ amount: Decimal) -> String {
        String(format: L10n(key), Formatters.current.money.trimmedStrings(amount, code: "RUB").full)
    }
}
