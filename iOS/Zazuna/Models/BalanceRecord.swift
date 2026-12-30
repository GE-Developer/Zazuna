//
//  BalanceRecord.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct BalanceRecord: Identifiable, Hashable {
    var id: UUID
    var amount: Decimal
    var currencyCode: String
    var day: Date
    var createdAt: Date
    
    init(id: UUID = UUID(), amount: Decimal, currencyCode: String, day: Date, createdAt: Date) {
        self.id = id
        self.amount = amount
        self.currencyCode = currencyCode
        self.day = day
        self.createdAt = createdAt
    }
    
    init(id: UUID = UUID(), amount: Decimal, currencyCode: String, now: Date, calendar: Calendar = .zazuna) {
        self.init(id: id, amount: amount, currencyCode: currencyCode, day: calendar.startOfDay(for: now), createdAt: now)
    }
    
    static func isOrdered(_ lhs: BalanceRecord, _ rhs: BalanceRecord) -> Bool {
        (lhs.day, lhs.createdAt, lhs.id.uuidString) < (rhs.day, rhs.createdAt, rhs.id.uuidString)
    }
}
