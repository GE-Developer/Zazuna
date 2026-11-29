//
//  Goal.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct Goal: Identifiable, Hashable {
    var id = UUID()
    var name = ""
    var icon = GoalIcon.star
    var currencyCode: String
    var target: Decimal?
    var deadline: Date?
    var note = ""
    var completedAt: Date?
    var createdAt = Date.now
    
    var isCompleted: Bool {
        completedAt != nil
    }
}
