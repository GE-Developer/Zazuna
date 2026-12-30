//
//  PaywallCatalog.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct PaywallCatalog: Equatable, Sendable {
    var tiers: [PremiumTier] {
        let offered: [PremiumTier] = switch tier {
        case .free: [.premium, .ultra]
        case .premium: [.ultra]
        case .ultra: []
        }
        return offered.filter { !plans(for: $0).isEmpty }
    }
    
    var isUpgrade: Bool {
        tier == .premium
    }
    
    static let minimumSaving = 5
    
    let options: [PaywallOption]
    let tier: PremiumTier
    
    func plans(for tier: PremiumTier) -> [PaywallOption] {
        options
            .filter { $0.product.tier == tier && (self.tier == .free || $0.product.isSubscription) }
            .sorted { Self.order($0.product.period) < Self.order($1.product.period) }
    }
    
    func startTier(preferring preferred: PremiumTier) -> PremiumTier? {
        tiers.contains(preferred) ? preferred : tiers.first
    }
    
    func defaultPlan(for tier: PremiumTier) -> PremiumProduct? {
        let plans = plans(for: tier)
        return (plans.first { $0.product.period == .year } ?? plans.first)?.product
    }
    
    func option(_ product: PremiumProduct) -> PaywallOption? {
        options.first { $0.product == product }
    }
    
    func saving(of option: PaywallOption) -> Int? {
        guard
            option.product.period == .year,
            let monthly = options.first(where: { $0.product.tier == option.product.tier && $0.product.period == .month }),
            monthly.amount > 0
        else { return nil }
        
        let share = (1 - option.amount / (monthly.amount * 12)) * 100
        let percent = Int(share.double.rounded(.down))
        return percent >= Self.minimumSaving ? percent : nil
    }
    
    private static func order(_ period: PremiumPeriod) -> Int {
        switch period {
        case .year: 0
        case .month: 1
        case .lifetime: 2
        }
    }
}
