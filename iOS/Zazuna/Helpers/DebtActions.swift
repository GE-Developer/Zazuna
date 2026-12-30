//
//  DebtActions.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class DebtActions: DeletionActions {
    var debtToShow: Debt?
    
    let changes: ChangeRunner
    let deletion = DeleteRequest<Debt>()
    
    private let store = DebtStore.shared
    private let router = AppRouter.shared
    
    init(changes: ChangeRunner = ChangeRunner()) {
        self.changes = changes
    }
    
    func deleteMessage(for debt: Debt) -> String {
        guard store.hasPayments(debt.id) else { return String(format: L10n("Debts.Delete.message"), debt.name) }
        return String(format: L10n("Debts.Delete.payments"), debt.name)
    }
    
    func save(_ debt: Debt, initial payment: DebtPayment? = nil) -> Bool {
        changes.run(.success) { try store.save(debt, initial: payment) }
    }
    
    func show(_ debt: Debt) {
        debtToShow = debt
    }
    
    func edit(_ debt: Debt) {
        router.editDebt(debt)
    }
    
    func addRepayment(to debt: Debt) {
        router.addRepayment(to: debt)
    }
    
    @discardableResult
    func delete(_ debt: Debt) -> Bool {
        changes.run { try store.delete(debt) }
    }
}
