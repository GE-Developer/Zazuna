//
//  GoalMoveItem.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct GoalMoveItem: Identifiable, Hashable {
    var subtitle: String?
    var accessibilityLabel: String
    
    var id: UUID { move.id }
    
    var isDeposit: Bool {
        move.kind == .deposit
    }
    
    let move: GoalMove
    let income: Spend?
    let category: PaymentCategory?
    let color: ShareColor
    let title: String
    let amount: MoneyStrings
    
    let convertedText: String?
}
