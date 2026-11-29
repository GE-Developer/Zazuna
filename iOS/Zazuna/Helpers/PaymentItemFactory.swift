//
//  PaymentItemFactory.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
struct PaymentItemFactory {
    private var money: MoneyFormatter {
        Formatters.current.money
    }
    
    private let recurrence = RecurrenceCalculator()
    
    func item(for payment: Payment, today: Date) -> PaymentItem {
        let dueDate = recurrence.nextDueDate(for: payment, from: payment.settledEnd(today: today))
        
        return PaymentItem(
            payment: payment,
            amount: money.strings(payment.amount, code: payment.currencyCode),
            dueDate: dueDate,
            duePeriod: dueDate.map { DuePeriod(from: today, to: $0) }
        )
    }
}
