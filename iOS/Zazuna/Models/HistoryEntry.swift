//
//  HistoryEntry.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct HistoryEntry: Identifiable, Hashable {
    let number: Int
    let date: Date
    let amount: Decimal?
    let isUpcoming: Bool
    
    var id: Int { number }
}
