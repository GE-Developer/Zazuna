//
//  GoalMove.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct GoalMove: Identifiable, Hashable, Convertible {
    var id = UUID()
    var goalID: UUID
    var incomeID: UUID?
    var kind = GoalMoveKind.deposit
    var amount: Decimal = 0
    var currencyCode: String
    var goalAmount: Decimal?
    var goalCode: String?
    var day = Calendar.zazuna.startOfDay(for: .now)
    var note = ""
    var createdAt = Date.now
    
    var snapshotAmount: Decimal? {
        goalAmount
    }
    
    var snapshotCode: String? {
        goalCode
    }
}
