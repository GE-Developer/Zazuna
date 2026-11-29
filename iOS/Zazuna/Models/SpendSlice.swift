//
//  SpendSlice.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct SpendSlice: Codable, Hashable {
    let id: String
    let title: String
    let colorIndex: Int?
    let amount: Decimal
}
