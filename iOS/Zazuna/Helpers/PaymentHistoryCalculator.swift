//
//  PaymentHistoryCalculator.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct PaymentHistoryCalculator {
    var calendar = Calendar.zazuna
    
    func history(of payment: Payment, today: Date) -> PaymentHistory {
        let recurrence = RecurrenceCalculator(calendar: calendar)
        let settled = payment.isArchived ? dayAfter(today) : payment.settledEnd(today: today, calendar: calendar)
        
        let past = recurrence
            .dueDates(for: payment, from: payment.firstBillDate, until: settled)
            .enumerated()
            .map {
                HistoryEntry(
                    number: $0.offset + 1,
                    date: $0.element,
                    amount: payment.price(on: $0.element, calendar: calendar),
                    isUpcoming: false
                )
            }
        
        let nextDate = payment.isArchived ? nil : recurrence.nextDueDate(for: payment, from: settled)
        let upcoming = nextDate.map {
            HistoryEntry(number: past.count + 1, date: $0, amount: payment.price(on: $0, calendar: calendar), isUpcoming: true)
        }
        
        let prices = past.compactMap(\.amount)
        let isUnknown = prices.isEmpty && (!past.isEmpty || payment.amount == nil)
        
        return PaymentHistory(
            entries: [upcoming].compactMap(\.self) + past.reversed(),
            totalSpent: isUnknown ? nil : prices.reduce(0, +)
        )
    }
    
    private func dayAfter(_ today: Date) -> Date {
        let day = calendar.startOfDay(for: today)
        return calendar.date(byAdding: .day, value: 1, to: day) ?? day
    }
}
