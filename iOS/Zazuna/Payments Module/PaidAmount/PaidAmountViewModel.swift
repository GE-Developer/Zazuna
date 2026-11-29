//
//  PaidAmountViewModel.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class PaidAmountViewModel {
    var amount: AmountInput
    
    var canSave: Bool {
        guard amount.text.isEmpty || (amount.value ?? 0) > 0 else { return false }
        return amount.hasChanges || !isMarked && amount.value != nil
    }
    
    var hasChanges: Bool {
        amount.hasChanges
    }
    
    var previewItem: PaymentItem {
        PaymentItem(
            payment: payment,
            amount: Formatters.current.money.strings(amount.value ?? payment.price(on: date), code: payment.currencyCode),
            dueDate: date,
            duePeriod: nil
        )
    }
    
    var dateText: String {
        Formatters.current.day.string(date)
    }
    
    var currencyCode: String {
        payment.currencyCode
    }
    
    var title: String {
        L10n("PaidAmount.mark")
    }
    
    var unmarkTitle: String {
        L10n("PaidAmount.unmark")
    }
    
    var hint: String {
        payment.amount == nil ? L10n("PaidAmount.hint") : L10n("PaidAmount.hint.priced")
    }
    
    let actions = PaymentActions()
    let titles = FormTitles()
    let isMarked: Bool
    
    private let payment: Payment
    private let date: Date
    private let store = PaymentStore.shared
    
    init(payment: Payment, date: Date) {
        self.payment = payment
        self.date = date
        isMarked = payment.paidAmount(on: date) != nil
        amount = AmountInput(payment.paidAmount(on: date) ?? payment.price(on: date))
    }
    
    func save() -> Bool {
        guard canSave else { return false }
        return mark(amount.value)
    }
    
    func unmark() -> Bool {
        mark(nil)
    }
    
    private func mark(_ amount: Decimal?) -> Bool {
        var payment = store.payment(id: payment.id) ?? payment
        payment.setPaidAmount(amount, on: date)
        return actions.save(payment)
    }
}
