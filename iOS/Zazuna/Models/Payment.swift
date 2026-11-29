//
//  Payment.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct Payment: Identifiable, Hashable, Recurring, Pausable {
    var id = UUID()
    var kind = PaymentKind.subscription
    var name: String
    var purpose = ""
    var amount: Decimal?
    var currencyCode: String
    var cycle = BillingCycle.monthly
    var firstBillDate: Date
    
    var lastBillDate: Date?
    
    var categoryID: UUID?
    var website = ""
    var icon = PaymentIcon.letter
    var colorHex: String?
    var reminder = ReminderOffset.none
    var isArchived = false
    var pauses: [PausePeriod] = []
    
    var pastPrices: [PastPrice] = []
    var paidAmounts: [String: Decimal] = [:]
    
    var sortOrder = 0
    var createdAt = Date.now
    
    var firstDate: Date {
        firstBillDate
    }
    
    var lastDate: Date? {
        lastBillDate
    }
    
    func price(on date: Date, calendar: Calendar = .zazuna) -> Decimal? {
        if let paid = paidAmount(on: date, calendar: calendar) { return paid }
        
        guard let past = pastPrices.first(where: { date < $0.end }) else { return amount }
        return past.amount
    }
    
    func paidAmount(on date: Date, calendar: Calendar = .zazuna) -> Decimal? {
        guard !paidAmounts.isEmpty else { return nil }
        return paidAmounts[calendar.dayString(from: date)]
    }
    
    func settledEnd(today: Date, calendar: Calendar = .zazuna) -> Date {
        let day = calendar.startOfDay(for: today)
        guard paidAmount(on: day, calendar: calendar) != nil else { return day }
        return calendar.date(byAdding: .day, value: 1, to: day) ?? day
    }
    
    mutating func setPaidAmount(_ amount: Decimal?, on date: Date) {
        paidAmounts[Calendar.zazuna.dayString(from: date)] = amount
    }
    
    mutating func rememberPrice(_ price: Decimal?, until today: Date) {
        let day = Calendar.zazuna.startOfDay(for: today)
        
        if pastPrices.last?.end != day {
            pastPrices.append(PastPrice(amount: price, end: day))
        }
    }
}
