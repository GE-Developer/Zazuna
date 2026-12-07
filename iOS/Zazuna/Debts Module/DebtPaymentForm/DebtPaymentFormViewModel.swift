//
//  DebtPaymentFormViewModel.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class DebtPaymentFormViewModel {
    var payment: DebtPayment
    var amount: AmountInput
    var paywall: PaywallReason?
    
    var title: String {
        L10n("Debts.payment")
    }
    
    var subtitle: String {
        debt.name
    }
    
    var hasChanges: Bool {
        payment != initialPayment || amount.hasChanges
    }
    
    var isDeleted: Bool {
        store.debt(id: payment.debtID) == nil || (!isNew && store.payment(id: payment.id) == nil)
    }
    
    var previewItem: DebtItem {
        factory.item(for: debt, payments: otherPayments + [editedPayment], today: .now)
    }
    
    var canSave: Bool {
        editedPayment.amount > 0 && !isOver
    }
    
    var hint: String? {
        guard isOver else { return nil }
        return String(format: L10n("Debts.payment.over"), money.trimmedStrings(available, code: debt.currencyCode).full)
    }
    
    var today: Date {
        Calendar.zazuna.startOfDay(for: .now)
    }
    
    var deleteTitle: String {
        L10n("Debts.payment.delete")
    }
    
    private var debt: Debt {
        store.debt(id: payment.debtID) ?? Debt(id: payment.debtID, currencyCode: payment.currencyCode)
    }
    
    private var otherPayments: [DebtPayment] {
        store.payments(of: payment.debtID).filter { $0.id != payment.id }
    }
    
    private var available: Decimal {
        calculator.left(of: debt, repaid: calculator.repaid(by: otherPayments))
    }
    
    private var isOver: Bool {
        editedPayment.amount > available
    }
    
    private var reopens: Bool {
        store.reopens(debt, repaid: calculator.repaid(by: otherPayments + [editedPayment]))
    }
    
    private var editedPayment: DebtPayment {
        var edited = payment
        edited.note = payment.note.trimmingCharacters(in: .whitespacesAndNewlines)
        edited.amount = amount.value ?? 0
        edited.day = Calendar.zazuna.startOfDay(for: payment.day)
        edited.currencyCode = debt.currencyCode
        return edited
    }
    
    private var money: MoneyFormatter {
        Formatters.current.money
    }
    
    let actions = DebtPaymentActions()
    let titles = FormTitles()
    let isNew: Bool
    
    private let initialPayment: DebtPayment
    private let store = DebtStore.shared
    private let purchases = PurchaseManager.shared
    private let factory = DebtItemFactory()
    private let calculator = DebtCalculator()
    
    init(payment: DebtPayment) {
        self.payment = payment
        initialPayment = payment
        isNew = DebtStore.shared.payment(id: payment.id) == nil
        amount = AmountInput(payment.amount > 0 ? payment.amount : nil)
    }
    
    func requestDelete() {
        actions.requestDelete(initialPayment)
    }
    
    func save() -> Bool {
        guard canSave else { return false }
        
        guard !reopens || store.canAdd(isPremium: purchases.isPremium) else {
            paywall = .debtLimit
            return false
        }
        
        return actions.save(editedPayment)
    }
}
