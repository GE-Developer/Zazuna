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
        guard let value = amount.value, value > 0 else { return false }
        return amount.hasChanges || !isMarked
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
    
    let actions = PaymentActions()
    let titles = CommonTitles()
    
    private let isMarked: Bool
    private let payment: Payment
    private let date: Date
    private let store = PaymentStore.shared
    
    init(payment: Payment, date: Date, amount named: Decimal? = nil) {
        self.payment = payment
        self.date = date
        let paidAmount = payment.paidAmount(on: date)
        isMarked = paidAmount != nil
        amount = AmountInput(paidAmount ?? payment.price(on: date))
        
        if let named {
            amount.fill(named)
        }
    }
    
    func save() -> Bool {
        guard canSave, let value = amount.value else { return false }
        return actions.changes.run(.success) { try store.setPaidAmount(value, on: date, of: payment.id) }
    }
}
