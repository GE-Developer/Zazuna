//
//  ImportRowItem.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct ImportRowItem: Identifiable {
    let id: UUID
    let title: String
    let subtitle: String?
    let money: MoneyStrings?
    let day: String?
    let isIncluded: Bool
    let isIncome: Bool
    let isWarning: Bool
    let accessibilityLabel: String
    let accessibilityValue: String
}
