//
//  BalanceRowItem.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct BalanceRowItem: Identifiable, Hashable {
    var id: UUID { record.id }
    
    let record: BalanceRecord
    let isStart: Bool
    let title: String
    let subtitle: String
    let amount: MoneyStrings
    let difference: String?
    let accessibilityLabel: String
}
