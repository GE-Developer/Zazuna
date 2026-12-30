//
//  LedgerItem.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct LedgerItem: Identifiable, Hashable {
    var subtitle: String?
    var accessibilityLabel: String
    
    var id: UUID { entry.id }
    
    var isIncome: Bool {
        entry.kind == .income
    }
    
    let entry: AssetEntry
    let color: ShareColor
    let title: String
    let amount: MoneyStrings
    
    let convertedText: String?
}
