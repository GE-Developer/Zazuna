//
//  SpendMonth.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct SpendMonth: Codable, Equatable {
    let month: String
    let amount: Decimal
    let categories: [SpendSlice]
}
