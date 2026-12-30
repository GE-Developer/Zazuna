//
//  WidgetBalance.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct WidgetBalance: Codable, Equatable {
    struct Change: Codable, Equatable {
        let day: String
        let amount: Decimal
        let excludedCount: Int
    }
    
    let day: String
    let amount: Decimal
    let excludedCount: Int
    let changes: [Change]
}
