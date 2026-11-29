//
//  FlowRowItem.swift
//  Zazuna
//
//  Created by GE-Developer
//

struct FlowRowItem: Identifiable, Hashable {
    let id: String
    let key: FlowKey
    let title: String
    let subtitle: String?
    let percent: String
    let category: PaymentCategory?
    let color: ShareColor
    let amount: MoneyStrings
    let isIncome: Bool
    let isSelected: Bool
    let accessibilityLabel: String
}
