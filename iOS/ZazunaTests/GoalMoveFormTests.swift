//
//  GoalMoveFormTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
struct GoalMoveFormTests {
    private var money: MoneyFormatter {
        Formatters.current.money
    }
    
    @Test func aDepositInAnotherCurrencyIsSavedAtTodaysRate() throws {
        let usage = try Usage()
        let trip = try usage.goal("Отпуск", target: 150_000, saved: 10_000)
        let draft = GoalMove(goalID: trip.id, currencyCode: "USD", day: Fixture.moment("2026-11-20", 18))
        let form = usage.run { GoalMoveFormViewModel(move: draft) }
        
        #expect(!form.canSave)
        
        form.amount.fill(100)
        
        #expect(form.subtitle == "Отпуск")
        #expect(usage.run { form.previewItem.savedAmount } == Decimal(19_000))
        #expect(usage.run { form.save() })
        
        let stored = try #require(usage.moves.move(id: draft.id))
        
        #expect(stored.amount == Decimal(100))
        #expect(stored.goalAmount == Decimal(9_000))
        #expect(stored.goalCode == "RUB")
        #expect(stored.day == Fixture.day("2026-11-20"))
    }
    
    @Test func onlyAWithdrawalIsLimitedByTheSavings() throws {
        let usage = try Usage()
        let trip = try usage.goal("Отпуск", saved: 10_000)
        let form = usage.run { GoalMoveFormViewModel(move: GoalMove(goalID: trip.id, amount: 10_001, currencyCode: "RUB")) }
        let saved = money.roundedStrings(Decimal(10_000), code: "RUB").full
        
        #expect(form.isDeposit)
        #expect(form.canSave)
        #expect(form.hint == nil)
        #expect(!form.hasChanges)
        
        form.kind = .withdrawal
        
        #expect(!form.isDeposit)
        #expect(form.hasChanges)
        #expect(!form.canSave)
        #expect(form.hint == String(format: L10n("Goals.withdrawal.hint"), saved))
        
        form.amount.fill(10_000)
        
        #expect(form.canSave)
        #expect(form.hint == nil)
        #expect(usage.run { form.previewItem.savedAmount } == Decimal(0))
    }
    
    @Test func anEditedWithdrawalIsNotCountedTwice() throws {
        let usage = try Usage()
        let trip = try usage.goal("Отпуск", saved: 10_000)
        let withdrawal = GoalMove(goalID: trip.id, kind: .withdrawal, amount: 8_000, currencyCode: "RUB", day: Fixture.day("2026-11-10"))
        try usage.moves.save(withdrawal)
        let form = usage.run { GoalMoveFormViewModel(move: withdrawal) }
        
        #expect(!form.isNew)
        #expect(form.canSave)
        
        form.amount.fill(10_000)
        
        #expect(form.canSave)
        
        form.amount.fill(10_001)
        
        #expect(!form.canSave)
    }
    
    @Test func withoutARateMoneyCanBeSetAsideButNotTakenBack() throws {
        let usage = try Usage()
        let trip = try usage.goal("Отпуск", saved: 10_000)
        let form = usage.run { GoalMoveFormViewModel(move: GoalMove(goalID: trip.id, amount: 5, currencyCode: "GEL")) }
        
        #expect(form.canSave)
        #expect(form.hint == nil)
        
        form.kind = .withdrawal
        
        #expect(!form.canSave)
        #expect(form.hint == L10n("Assets.noRate"))
    }
    
    @Test func anAmountToCheckIsNamedUntilAnErrorMattersMore() throws {
        let usage = try Usage()
        let trip = try usage.goal("Отпуск", saved: 10_000)
        let draft = GoalMove(goalID: trip.id, kind: .withdrawal, amount: 5_000, currencyCode: "RUB")
        let form = usage.run { GoalMoveFormViewModel(move: draft, marks: [.amount, .currency]) }
        let saved = money.roundedStrings(Decimal(10_000), code: "RUB").full
        
        #expect(form.canSave)
        #expect(form.hint == L10n("AI.check.amountCurrency"))
        
        form.amount.fill(10_001)
        
        #expect(form.hint == String(format: L10n("Goals.withdrawal.hint"), saved))
    }
    
    @Test func aProposalKeepsTheOldRateUntilTheAmountChanges() throws {
        let usage = try Usage()
        let trip = try usage.goal("Отпуск")
        var stored = GoalMove(goalID: trip.id, amount: 100, currencyCode: "USD", day: Fixture.day("2026-10-05"))
        stored.goalAmount = 8_000
        stored.goalCode = "RUB"
        try usage.moves.save(stored)
        var renamed = stored
        renamed.note = "Премия"
        var raised = stored
        raised.amount = 120
        let note = usage.run { GoalMoveFormViewModel(move: renamed, original: stored) }
        let amount = usage.run { GoalMoveFormViewModel(move: raised, original: stored) }
        
        #expect(note.hasChanges)
        #expect(usage.run { note.save() })
        #expect(usage.moves.move(id: stored.id)?.goalAmount == Decimal(8_000))
        #expect(usage.moves.move(id: stored.id)?.note == "Премия")
        #expect(usage.run { amount.save() })
        #expect(usage.moves.move(id: stored.id)?.goalAmount == Decimal(10_800))
    }
    
    @Test func theFormClosesWithItsMoveOrItsGoal() throws {
        let usage = try Usage()
        let trip = try usage.goal("Отпуск", saved: 10_000)
        let deposit = try #require(usage.moves.moves(of: trip.id).first)
        let edit = usage.run { GoalMoveFormViewModel(move: deposit) }
        let new = usage.run { GoalMoveFormViewModel(move: GoalMove(goalID: trip.id, currencyCode: "RUB")) }
        
        #expect(!edit.isDeleted)
        #expect(!new.isDeleted)
        
        try usage.moves.delete(deposit)
        
        #expect(edit.isDeleted)
        #expect(!new.isDeleted)
        
        try usage.goals.delete(trip)
        
        #expect(new.isDeleted)
    }
}
