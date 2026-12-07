//
//  DebtPaymentActions.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class DebtPaymentActions {
    var paywall: PaywallReason?
    
    let changes = ChangeRunner()
    let deletion = DeleteRequest<DebtPayment>()
    
    private let store = DebtStore.shared
    private let router = AppRouter.shared
    private let purchases = PurchaseManager.shared
    private let calculator = DebtCalculator()
    
    func deleteMessage(for payment: DebtPayment) -> String {
        L10n("Debts.Delete.payment")
    }
    
    func save(_ payment: DebtPayment) -> Bool {
        changes.run(.success) { try store.save(payment) }
    }
    
    func edit(_ payment: DebtPayment) {
        router.editRepayment(payment)
    }
    
    func requestDelete(_ payment: DebtPayment) {
        deletion.request(payment)
    }
    
    func delete(_ payment: DebtPayment) {
        if let debt = store.debt(id: payment.debtID) {
            let rest = store.payments(of: debt.id).filter { $0.id != payment.id }
            
            guard !store.reopens(debt, repaid: calculator.repaid(by: rest)) || store.canAdd(isPremium: purchases.isPremium) else {
                paywall = .debtLimit
                return
            }
        }
        
        changes.run { try store.delete(payment) }
    }
}
