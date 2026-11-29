//
//  IncomeHistoryEntry.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct IncomeHistoryEntry: Identifiable, Hashable {
    let date: Date
    let status: IncomeStatus
    let amount: Decimal?
    let currencyCode: String
    var spend: Spend?
    
    var id: String {
        spend?.id.uuidString ?? Calendar.zazuna.dayString(from: date)
    }
}
