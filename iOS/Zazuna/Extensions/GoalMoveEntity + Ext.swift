//
//  GoalMoveEntity + Ext.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

extension GoalMoveEntity {
    var move: GoalMove? {
        guard
            let id,
            let currencyCode = income?.currencyCode ?? currencyCode,
            let goalID = goal?.id,
            let day = Calendar.zazuna.date(fromDay: income?.day ?? day ?? "")
        else { return nil }
        
        return GoalMove(
            id: id,
            goalID: goalID,
            incomeID: income?.id,
            kind: GoalMoveKind(rawValue: kind ?? "") ?? .deposit,
            amount: amount as Decimal? ?? 0,
            currencyCode: currencyCode,
            goalAmount: goalAmount as Decimal?,
            goalCode: goalCode,
            day: day,
            note: note ?? "",
            createdAt: createdAt ?? day
        )
    }
    
    func update(from move: GoalMove, goal: GoalEntity) {
        id = move.id
        kind = move.kind.rawValue
        amount = move.amount as NSDecimalNumber
        currencyCode = move.currencyCode
        goalAmount = move.goalAmount.map { $0 as NSDecimalNumber }
        goalCode = move.goalCode
        day = Calendar.zazuna.dayString(from: move.day)
        note = move.note
        createdAt = move.createdAt
        self.goal = goal
    }
}
