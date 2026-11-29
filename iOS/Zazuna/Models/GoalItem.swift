//
//  GoalItem.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct GoalItem: Identifiable, Hashable {
    var color: ShareColor
    
    let goal: Goal
    let saved: MoneyStrings
    let savedAmount: Decimal
    let status: GoalStatus
    let accessibilityLabel: String
    
    let targetText: String?
    let subtitle: String?
    let progress: Double?
    let monthlyNeed: Decimal?
    let isApproximate: Bool
    
    var id: UUID { goal.id }
}
