//
//  SimilarPaymentFinder.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct SimilarPaymentFinder {
    var calendar = Calendar.zazuna
    
    private let dayWindow = 2
    private let minNameLength = 3
    
    func payment(similarTo spend: Spend, in payments: [Payment]) -> Payment? {
        let note = spend.note.trimmingCharacters(in: .whitespacesAndNewlines)
        return payments.first { hasName(of: $0, in: note) || isCharge(of: $0, like: spend) }
    }
    
    private func hasName(of payment: Payment, in note: String) -> Bool {
        guard note.count >= minNameLength, payment.name.count >= minNameLength else { return false }
        return note.localizedCaseInsensitiveContains(payment.name) || payment.name.localizedCaseInsensitiveContains(note)
    }
    
    private func isCharge(of payment: Payment, like spend: Spend) -> Bool {
        guard
            spend.amount > 0,
            payment.currencyCode == spend.currencyCode,
            let start = calendar.date(byAdding: .day, value: -dayWindow, to: spend.day),
            let end = calendar.date(byAdding: .day, value: dayWindow + 1, to: spend.day)
        else { return false }
        
        return RecurrenceCalculator(calendar: calendar)
            .dueDates(for: payment, from: start, until: end)
            .contains { payment.price(on: $0) == spend.amount }
    }
}
