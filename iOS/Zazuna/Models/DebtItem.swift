//
//  DebtItem.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct DebtItem: Identifiable, Hashable {
    var color: ShareColor
    
    let debt: Debt
    let left: MoneyStrings
    let leftAmount: Decimal
    let status: DebtStatus
    let accessibilityLabel: String
    
    let totalText: String?
    let subtitle: String?
    let progress: Double?
    let monthlyNeed: Decimal?
    
    var id: UUID { debt.id }
}
