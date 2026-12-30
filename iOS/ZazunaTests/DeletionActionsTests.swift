//
//  DeletionActionsTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
struct DeletionActionsTests {
    @Test func debtIsAskedAboutThenDeletedThroughTheSharedActions() throws {
        let usage = try Usage()
        let loan = Debt(name: "Ипотека", amount: 120_000, currencyCode: "RUB")
        try usage.debts.save(loan)
        let actions = usage.run { DebtActions() }
        
        usage.run { actions.requestDelete(loan) }
        
        #expect(actions.deletion.item == loan)
        #expect(actions.deletion.isPresented)
        #expect(usage.debts.debt(id: loan.id) != nil)
        
        #expect(usage.run { actions.delete(loan) })
        
        #expect(usage.debts.debt(id: loan.id) == nil)
        #expect(!actions.changes.isShowingError)
    }
}
