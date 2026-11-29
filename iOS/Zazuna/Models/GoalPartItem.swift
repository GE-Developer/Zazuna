//
//  GoalPartItem.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct GoalPartItem: Identifiable, Hashable {
    let goal: Goal
    let amount: MoneyStrings
    
    var id: UUID { goal.id }
}
