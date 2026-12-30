//
//  PremiumProduct.swift
//  Zazuna
//
//  Created by GE-Developer
//

enum PremiumProduct: String, CaseIterable, Codable, Identifiable, Sendable {
    case ultraYearly = "zazuna.ultra.yearly"
    case ultraMonthly = "zazuna.ultra.monthly"
    case premiumYearly = "zazuna.premium.yearly"
    case premiumMonthly = "zazuna.premium.monthly"
    case premiumLifetime = "zazuna.premium.lifetime"
    
    var id: String { rawValue }
    
    var tier: PremiumTier {
        switch self {
        case .ultraYearly, .ultraMonthly: .ultra
        case .premiumYearly, .premiumMonthly, .premiumLifetime: .premium
        }
    }
    
    var period: PremiumPeriod {
        switch self {
        case .ultraYearly, .premiumYearly: .year
        case .ultraMonthly, .premiumMonthly: .month
        case .premiumLifetime: .lifetime
        }
    }
    
    var isSubscription: Bool {
        period != .lifetime
    }
    
    init?(productID: String) {
        self.init(rawValue: productID)
    }
}
