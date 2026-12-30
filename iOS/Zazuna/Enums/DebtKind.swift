//
//  DebtKind.swift
//  Zazuna
//
//  Created by GE-Developer
//

enum DebtKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case borrowed
    case lent
    
    var id: String { rawValue }
    
    @MainActor
    var title: String {
        switch self {
        case .borrowed: L10n("DebtKind.borrowed")
        case .lent: L10n("DebtKind.lent")
        }
    }
    
    @MainActor
    var leftTitle: String {
        switch self {
        case .borrowed: L10n("Debts.left")
        case .lent: L10n("Debts.Lent.left")
        }
    }
    
    @MainActor
    var emptyTitle: String {
        switch self {
        case .borrowed: L10n("Debts.Borrowed.Empty.title")
        case .lent: L10n("Debts.Lent.Empty.title")
        }
    }
    
    @MainActor
    var paymentsEmptyMessage: String {
        switch self {
        case .borrowed: L10n("Debts.Payments.Empty.message")
        case .lent: L10n("Debts.Lent.Payments.Empty.message")
        }
    }
    
    @MainActor
    var overFormat: String {
        switch self {
        case .borrowed: L10n("Debts.payment.over")
        case .lent: L10n("Debts.Lent.payment.over")
        }
    }
}
