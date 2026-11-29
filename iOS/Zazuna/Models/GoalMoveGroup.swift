//
//  GoalMoveGroup.swift
//  Zazuna
//
//  Created by GE-Developer
//

struct GoalMoveGroup: Identifiable, Hashable {
    let id: String
    let title: String
    let total: MoneyStrings
    let items: [GoalMoveItem]
}
