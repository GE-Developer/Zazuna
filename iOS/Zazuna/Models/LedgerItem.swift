//
//  LedgerItem.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct LedgerItem: Identifiable, Hashable {
    let entry: AssetEntry
    let color: ShareColor
    let title: String
    let subtitle: String?
    let amount: MoneyStrings
    
    let convertedText: String?
    let accessibilityLabel: String
    
    var id: UUID { entry.id }
    
    var isIncome: Bool {
        entry.kind == .income
    }
}
