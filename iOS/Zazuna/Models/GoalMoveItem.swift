//
//  GoalMoveItem.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct GoalMoveItem: Identifiable, Hashable {
    let move: GoalMove
    let income: Spend?
    let category: PaymentCategory?
    let color: ShareColor
    let title: String
    let subtitle: String?
    let amount: MoneyStrings
    let accessibilityLabel: String
    
    let convertedText: String?
    
    var id: UUID { move.id }
    
    var isDeposit: Bool {
        move.kind == .deposit
    }
}
