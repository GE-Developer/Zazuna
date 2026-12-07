//
//  LockedKind.swift
//  Zazuna
//
//  Created by GE-Developer
//

enum LockedKind {
    case payments
    case assets
    case goals
    case debts
    
    @MainActor
    var title: String {
        L10n("Locked.title")
    }
    
    @MainActor
    var message: String {
        switch self {
        case .payments: L10n("Locked.payments.message")
        case .assets: L10n("Locked.assets.message")
        case .goals: L10n("Locked.goals.message")
        case .debts: L10n("Locked.debts.message")
        }
    }
    
    @MainActor
    var rowTitle: String {
        switch self {
        case .payments: L10n("Locked.payment")
        case .assets: L10n("Locked.asset")
        case .goals: L10n("Locked.goal")
        case .debts: L10n("Locked.debt")
        }
    }
    
    @MainActor
    var rowHint: String {
        L10n("Locked.hint")
    }
}
