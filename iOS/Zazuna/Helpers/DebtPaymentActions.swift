//
//  DebtPaymentActions.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class DebtPaymentActions: DeletionActions {
    var paywall: PaywallReason?
    
    let changes: ChangeRunner
    let deletion = DeleteRequest<DebtPayment>()
    
    private let store = DebtStore.shared
    private let router = AppRouter.shared
    private let calculator = DebtCalculator()
    
    init(changes: ChangeRunner = ChangeRunner()) {
        self.changes = changes
    }
    
    func deleteMessage(for payment: DebtPayment) -> String {
        L10n("Debts.Delete.payment")
    }
    
    func save(_ payment: DebtPayment) -> Bool {
        changes.run(.success) { try store.save(payment) }
    }
    
    func edit(_ payment: DebtPayment) {
        router.editRepayment(payment)
    }
    
    @discardableResult
    func delete(_ payment: DebtPayment) -> Bool {
        if let debt = store.debt(id: payment.debtID) {
            let rest = store.payments(of: debt.id).filter { $0.id != payment.id }
            
            guard store.allowsReopening(debt, repaid: calculator.repaid(by: rest)) else {
                paywall = .debtLimit
                return false
            }
        }
        
        return changes.run { try store.delete(payment) }
    }
}
