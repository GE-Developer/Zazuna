//
//  PaymentsSegment.swift
//  Zazuna
//
//  Created by GE-Developer
//

enum PaymentsSegment: String, CaseIterable, Identifiable {
    case subscriptions
    case bills
    case spends
    
    var id: String { rawValue }
    
    var paymentKind: PaymentKind? {
        switch self {
        case .subscriptions: .subscription
        case .bills: .expense
        case .spends: nil
        }
    }
    
    @MainActor
    var title: String {
        switch self {
        case .subscriptions: PaymentKind.subscription.pluralTitle
        case .bills: L10n("Segment.bills")
        case .spends: L10n("Segment.oneTime")
        }
    }
    
    @MainActor
    var addTitle: String {
        paymentKind?.addActionTitle ?? JournalKind.spending.addTitle
    }
    
    init(_ kind: PaymentKind) {
        switch kind {
        case .subscription: self = .subscriptions
        case .expense: self = .bills
        }
    }
}
