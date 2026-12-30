//
//  PremiumPeriod.swift
//  Zazuna
//
//  Created by GE-Developer
//

enum PremiumPeriod: String, Codable, Sendable {
    case month
    case year
    case lifetime
    
    @MainActor
    var title: String {
        switch self {
        case .month: L10n("Paywall.plan.monthly")
        case .year: L10n("Paywall.plan.yearly")
        case .lifetime: L10n("Paywall.plan.lifetime")
        }
    }
}
