//
//  GoalPartItem.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct GoalPartItem: Identifiable, Hashable {
    var id: UUID { goal.id }
    
    let goal: Goal
    let amount: MoneyStrings
}
