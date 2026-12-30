//
//  GoalEntity + Ext.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

extension GoalEntity {
    var goal: Goal? {
        guard let id, let name, let currencyCode else { return nil }
        
        return Goal(
            id: id,
            name: name,
            icon: GoalIcon(rawValue: icon ?? "") ?? .star,
            currencyCode: currencyCode,
            target: target as Decimal?,
            deadline: deadline.flatMap { Calendar.zazuna.date(fromDay: $0) },
            note: note ?? "",
            completedAt: completedAt,
            createdAt: createdAt ?? .now
        )
    }
    
    func update(from goal: Goal) {
        id = goal.id
        name = goal.name
        icon = goal.icon.rawValue
        currencyCode = goal.currencyCode
        target = goal.target.map { $0 as NSDecimalNumber }
        deadline = goal.deadline.map { Calendar.zazuna.dayString(from: $0) }
        note = goal.note
        completedAt = goal.completedAt
        createdAt = goal.createdAt
    }
}
