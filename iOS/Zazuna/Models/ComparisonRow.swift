//
//  ComparisonRow.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct ComparisonRow: Identifiable, Hashable {
    let id: String
    let title: String
    let category: PaymentCategory?
    let isRegular: Bool
    let color: ShareColor
    let amount: MoneyStrings
    let change: String
}
