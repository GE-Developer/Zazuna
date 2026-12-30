//
//  DraftsCardItem.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct DraftsCardItem: Equatable {
    let id: UUID
    let summary: String
    let rows: [DraftRowItem]
    let goals: [GoalItem]
    let goalTitle: String
    let newGoalTitle: String
    let moreTitle: String
    let button: CardButtonItem?
}
