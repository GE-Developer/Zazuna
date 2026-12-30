//
//  GoalDetailTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
struct GoalDetailTests {
    @Test func moneyIsTakenOutOnlyWhileThereIsSome() throws {
        let usage = try Usage()
        let trip = try usage.goal("Отпуск")
        
        try usage.run {
            let screen = GoalDetailViewModel(goal: trip)
            #expect(screen.moveKinds == [.deposit])
            
            try usage.moves.save(move(.deposit, 1_000, on: "2026-11-10", to: trip))
            #expect(screen.moveKinds == [.deposit, .withdrawal])
            
            try usage.moves.save(move(.withdrawal, 1_000, on: "2026-11-12", to: trip))
            #expect(screen.moveKinds == [.deposit])
        }
    }
    
    @Test func aPartOfAnIncomeOpensTheIncomeAndAMoveItsForm() throws {
        let usage = try Usage()
        let trip = try usage.goal("Отпуск", saved: 1_000)
        let deposit = try #require(usage.moves.moves(of: trip.id).first)
        let salary = try usage.spend(90_000, on: "2026-11-05", note: "Зарплата", kind: .income)
        try usage.goalService.save(income: salary, shares: [GoalShare(goalID: trip.id, amount: 9_000)])
        
        try usage.run {
            let screen = GoalDetailViewModel(goal: trip)
            let items = try #require(screen.groups.first?.items)
            
            #expect(items.map(\.move.amount) == [9_000, 1_000])
            
            screen.open(items[0])
            #expect(screen.spendActions.spendToShow?.id == salary.id)
            #expect(usage.router.goalMoveForm == nil)
            
            screen.open(items[1])
            #expect(usage.router.goalMoveForm?.id == deposit.id)
        }
    }
    
    @Test func theFooterTellsWhatIsLeftAndThenTheDayItWasReached() throws {
        let usage = try Usage()
        let trip = try usage.goal("Отпуск", target: 1_000, saved: 400)
        
        try usage.run {
            let screen = GoalDetailViewModel(goal: trip)
            let formatters = Formatters.current
            
            #expect(screen.footerText == String(format: L10n("Goals.left"), formatters.money.roundedStrings(600, code: "RUB").full))
            
            try usage.moves.save(move(.deposit, 600, on: "2026-11-20", to: trip))
            try usage.moves.save(move(.deposit, 50, on: "2026-11-25", to: trip))
            
            #expect(screen.isReached)
            #expect(screen.footerText == String(format: L10n("Goals.reached.on"), formatters.incomeDates.dayText(Fixture.day("2026-11-20"), today: Usage.now)))
            
            screen.complete()
            
            #expect(screen.isCompleted)
            #expect(!screen.isReached)
            
            try usage.goals.delete(trip)
            
            #expect(screen.isDeleted)
            #expect(!screen.hasMoves)
        }
    }
    
    // MARK: - Helpers
    
    private func move(_ kind: GoalMoveKind, _ amount: Decimal, on day: String, to goal: Goal) -> GoalMove {
        GoalMove(goalID: goal.id, kind: kind, amount: amount, currencyCode: goal.currencyCode, day: Fixture.day(day))
    }
}
