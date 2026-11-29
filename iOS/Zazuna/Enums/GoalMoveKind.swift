//
//  GoalMoveKind.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

enum GoalMoveKind: String, CaseIterable, Identifiable {
    case deposit
    case withdrawal
    
    var id: String { rawValue }
    
    var sign: Decimal {
        self == .deposit ? 1 : -1
    }
    
    @MainActor
    var title: String {
        switch self {
        case .deposit: L10n("Goals.deposit")
        case .withdrawal: L10n("Goals.withdrawal")
        }
    }
    
    @MainActor
    var actionTitle: String {
        switch self {
        case .deposit: L10n("Goals.add.money")
        case .withdrawal: L10n("Goals.withdraw")
        }
    }
}
