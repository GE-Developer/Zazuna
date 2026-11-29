//
//  WidgetSample.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct WidgetSample {
    var calendar = Calendar.zazuna
    
    private let currencyCode = "USD"
    
    private let payments: [(preset: ExpensePreset, days: Int, amount: Decimal)] = [
        (.gas, -6, 38),
        (.garbage, -3, 12),
        (.internet, 1, 35),
        (.electricity, 3, 62),
        (.courses, 4, 49),
        (.mobile, 6, 20),
        (.rent, 9, 850),
        (.carInsurance, 15, 120)
    ]
    
    func entry(at now: Date, title: (ExpensePreset) -> String) -> WidgetEntry {
        let schedule = WidgetSchedule(today: now, baseCode: currencyCode, dues: dues(at: now, title: title))
        return WidgetEntry(date: now, content: .schedule(schedule))
    }
    
    private func dues(at now: Date, title: (ExpensePreset) -> String) -> [PaymentDue] {
        payments.compactMap { payment in
            calendar.date(byAdding: .day, value: payment.days, to: now).map { date in
                PaymentDue(
                    paymentID: UUID(),
                    name: title(payment.preset),
                    amount: payment.amount,
                    currencyCode: currencyCode,
                    baseAmount: payment.amount,
                    day: calendar.dayString(from: date),
                    isPaid: false,
                    colorHex: payment.preset.colorHex,
                    iconValue: PaymentIcon.expense(payment.preset).storedValue
                )
            }
        }
    }
}
