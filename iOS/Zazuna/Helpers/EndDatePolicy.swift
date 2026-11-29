//
//  EndDatePolicy.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct EndDatePolicy {
    var calendar = Calendar.zazuna
    
    func defaultEnd(for payment: Payment) -> Date {
        RecurrenceCalculator(calendar: calendar).lastDueDateInFirstYear(for: payment)
    }
    
    func end(for payment: Payment, keepsChoice: Bool) -> Date? {
        guard let last = payment.lastBillDate else { return nil }
        
        let isValid = calendar.startOfDay(for: last) >= calendar.startOfDay(for: payment.firstBillDate)
        return keepsChoice && isValid ? last : defaultEnd(for: payment)
    }
}
