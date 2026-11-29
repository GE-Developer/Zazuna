//
//  PaymentHistory.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct PaymentHistory: Equatable {
    let entries: [HistoryEntry]
    let totalSpent: Decimal?
    let unpricedCount: Int
}
