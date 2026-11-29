//
//  LedgerLine.swift
//  Zazuna
//
//  Created by GE-Developer
//

struct LedgerLine: Hashable {
    let amount: MoneyStrings
    let period: String
    let isIncome: Bool
    let accessibilityLabel: String
}
