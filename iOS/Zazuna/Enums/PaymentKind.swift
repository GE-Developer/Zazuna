//
//  PaymentKind.swift
//  Zazuna
//
//  Created by GE-Developer
//

enum PaymentKind: String, CaseIterable, Identifiable {
    case subscription
    case expense
    
    var id: String { rawValue }
    
    @MainActor
    var title: String {
        switch self {
        case .subscription: L10n("PaymentKind.subscription")
        case .expense: L10n("PaymentKind.expense")
        }
    }
    
    @MainActor
    var pluralTitle: String {
        switch self {
        case .subscription: L10n("PaymentKind.subscription.plural")
        case .expense: L10n("PaymentKind.expense.plural")
        }
    }
    
    @MainActor
    var addTitle: String {
        switch self {
        case .subscription: L10n("PaymentKind.subscription.add")
        case .expense: L10n("PaymentKind.expense.add")
        }
    }
    
    @MainActor
    var addActionTitle: String {
        switch self {
        case .subscription: L10n("PaymentKind.subscription.addAction")
        case .expense: L10n("PaymentKind.expense.addAction")
        }
    }
    
    @MainActor
    var emptyTitle: String {
        switch self {
        case .subscription: L10n("PaymentKind.subscription.empty")
        case .expense: L10n("PaymentKind.expense.empty")
        }
    }
    
    @MainActor
    var emptyMessage: String {
        switch self {
        case .subscription: L10n("PaymentKind.subscription.empty.message")
        case .expense: L10n("PaymentKind.expense.empty.message")
        }
    }
    
    @MainActor
    var editTitle: String {
        switch self {
        case .subscription: L10n("PaymentKind.subscription.edit")
        case .expense: L10n("PaymentKind.expense.edit")
        }
    }
}
