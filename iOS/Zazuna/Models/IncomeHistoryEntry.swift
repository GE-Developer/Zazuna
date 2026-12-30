//
//  IncomeHistoryEntry.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct IncomeHistoryEntry: Identifiable, Hashable {
    var id: String {
        spend?.id.uuidString ?? Calendar.zazuna.dayString(from: date)
    }
    
    let date: Date
    let status: IncomeStatus
    let amount: Decimal?
    let currencyCode: String
    let spend: Spend?
    
    init(date: Date, status: IncomeStatus, amount: Decimal?, currencyCode: String, spend: Spend? = nil) {
        self.date = date
        self.status = status
        self.amount = amount
        self.currencyCode = currencyCode
        self.spend = spend
    }
}
