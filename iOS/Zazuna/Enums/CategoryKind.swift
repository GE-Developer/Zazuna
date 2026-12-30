//
//  CategoryKind.swift
//  Zazuna
//
//  Created by GE-Developer
//

enum CategoryKind: String, Codable, CaseIterable, Identifiable {
    case subscription
    case expense
    case spending
    case income
    
    var id: String { rawValue }
    
    var paymentKind: PaymentKind? {
        PaymentKind(rawValue: rawValue)
    }
    
    @MainActor
    var pluralTitle: String {
        switch self {
        case .subscription: PaymentKind.subscription.pluralTitle
        case .expense: PaymentKind.expense.pluralTitle
        case .spending: L10n("Spends.title")
        case .income: L10n("Income.title")
        }
    }
    
    init(_ kind: PaymentKind) {
        switch kind {
        case .subscription: self = .subscription
        case .expense: self = .expense
        }
    }
}
