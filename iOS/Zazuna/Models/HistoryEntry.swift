//
//  HistoryEntry.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct HistoryEntry: Identifiable, Hashable {
    var id: Int { number }
    
    let number: Int
    let date: Date
    let amount: Decimal?
    let isUpcoming: Bool
}
