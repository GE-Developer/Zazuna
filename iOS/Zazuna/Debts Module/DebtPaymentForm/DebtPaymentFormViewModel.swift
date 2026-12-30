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
        factory.item(for: debt, payments: otherPayments + [editedPayment], today: AppDependencies.now, namesSide: true)
    }
    
    var canSave: Bool {
        editedPayment.amount > 0 && !isOver
    }
    
    var hint: String? {
        guard isOver else { return hints.amount }
        return String(format: debt.kind.overFormat, money.trimmedStrings(available, code: debt.currencyCode).full)
    }
    
    var today: Date {
        Calendar.zazuna.startOfDay(for: AppDependencies.now)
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
    let titles = CommonTitles()
    let isNew: Bool
    let hints: AIMarkHints
    
    private let initialPayment: DebtPayment
    private let store = DebtStore.shared
    private let factory = DebtItemFactory()
    private let calculator = DebtCalculator()
    
    init(payment: DebtPayment, marks: Set<AIField> = []) {
        self.payment = payment
        hints = AIMarkHints(marks: marks)
        initialPayment = payment
        isNew = DebtStore.shared.payment(id: payment.id) == nil
        amount = AmountInput(payment.amount > 0 ? payment.amount : nil)
    }
    
    func requestDelete() {
        actions.requestDelete(initialPayment)
    }
    
    func save() -> Bool {
        guard canSave else { return false }
        
        guard store.allowsReopening(debt, repaid: calculator.repaid(by: otherPayments + [editedPayment])) else {
            actions.paywall = .debtLimit
            return false
        }
        
        return actions.save(editedPayment)
    }
}
