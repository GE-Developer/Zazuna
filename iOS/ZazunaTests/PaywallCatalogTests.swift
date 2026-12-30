//
//  PaywallCatalogTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

struct PaywallCatalogTests {
    private let options = [
        PaywallOption(product: .premiumLifetime, price: "$149.99", amount: Decimal(string: "149.99")!, monthlyPrice: nil, trialDays: nil),
        PaywallOption(product: .premiumMonthly, price: "$1.99", amount: Decimal(string: "1.99")!, monthlyPrice: nil, trialDays: nil),
        PaywallOption(product: .premiumYearly, price: "$19.99", amount: Decimal(string: "19.99")!, monthlyPrice: "$1.67", trialDays: nil),
        PaywallOption(product: .ultraMonthly, price: "$4.99", amount: Decimal(string: "4.99")!, monthlyPrice: nil, trialDays: 3),
        PaywallOption(product: .ultraYearly, price: "$49.99", amount: Decimal(string: "49.99")!, monthlyPrice: "$4.17", trialDays: 3)
    ]
    
    @Test func freeUserSeesBothTiersWithYearFirstAndLifetimeLast() {
        let catalog = PaywallCatalog(options: options, tier: .free)
        
        #expect(catalog.tiers == [.premium, .ultra])
        #expect(!catalog.isUpgrade)
        #expect(catalog.plans(for: .premium).map(\.product) == [.premiumYearly, .premiumMonthly, .premiumLifetime])
        #expect(catalog.plans(for: .ultra).map(\.product) == [.ultraYearly, .ultraMonthly])
        #expect(catalog.defaultPlan(for: .premium) == .premiumYearly)
        #expect(catalog.defaultPlan(for: .ultra) == .ultraYearly)
        #expect(catalog.startTier(preferring: .premium) == .premium)
        #expect(catalog.startTier(preferring: .ultra) == .ultra)
    }
    
    @Test func premiumUserSeesOnlyUltraWithoutLifetime() {
        let catalog = PaywallCatalog(options: options, tier: .premium)
        
        #expect(catalog.tiers == [.ultra])
        #expect(catalog.isUpgrade)
        #expect(catalog.plans(for: .premium).isEmpty == false)
        #expect(catalog.plans(for: .premium).allSatisfy { $0.product.isSubscription })
        #expect(catalog.startTier(preferring: .premium) == .ultra)
    }
    
    @Test func ultraUserIsOfferedNothing() {
        let catalog = PaywallCatalog(options: options, tier: .ultra)
        
        #expect(catalog.tiers.isEmpty)
        #expect(catalog.startTier(preferring: .ultra) == nil)
    }
    
    @Test func missingUltraHidesItsTier() {
        let catalog = PaywallCatalog(options: options.filter { $0.product.tier == .premium }, tier: .free)
        
        #expect(catalog.tiers == [.premium])
        #expect(catalog.startTier(preferring: .ultra) == .premium)
        #expect(PaywallCatalog(options: catalog.options, tier: .premium).tiers.isEmpty)
    }
    
    @Test func yearlySavingIsRoundedDownAndHiddenWhenSmall() {
        let catalog = PaywallCatalog(options: options, tier: .free)
        
        #expect(catalog.saving(of: options[2]) == 16)
        #expect(catalog.saving(of: options[4]) == 16)
        #expect(catalog.saving(of: options[1]) == nil)
        #expect(catalog.saving(of: options[0]) == nil)
        
        let close = PaywallOption(product: .premiumYearly, price: "", amount: Decimal(23), monthlyPrice: nil, trialDays: nil)
        #expect(PaywallCatalog(options: [options[1], close], tier: .free).saving(of: close) == nil)
        
        let alone = PaywallCatalog(options: [options[2]], tier: .free)
        #expect(alone.saving(of: options[2]) == nil)
        #expect(alone.defaultPlan(for: .premium) == .premiumYearly)
    }
    
    @Test func reasonsOpenTheRightTier() {
        #expect(PaywallReason.general.tier == .premium)
        #expect(PaywallReason.limit.tier == .premium)
        #expect(PaywallReason.ai.tier == .premium)
        #expect(PaywallReason.ultra.tier == .ultra)
    }
    
    @Test func facetsCoverTheWholeAreaTheSameWayEveryTime() {
        let pattern = FacetPattern(width: 100, height: 44, cell: 22)
        let area = pattern.facets.reduce(0.0) { sum, facet in
            let a = facet.points[0], b = facet.points[1], c = facet.points[2]
            return sum + abs((b.x - a.x) * (c.y - a.y) - (c.x - a.x) * (b.y - a.y)) / 2
        }
        
        #expect(pattern.facets.count == 5 * 2 * 2)
        #expect(abs(area - 110 * 44) < 0.001)
        #expect(pattern == FacetPattern(width: 100, height: 44, cell: 22))
        #expect(pattern.facets.allSatisfy { $0.opacity >= 0.03 && $0.opacity <= 0.12 })
        #expect(FacetPattern(width: 0, height: 44, cell: 22).facets.isEmpty)
    }
}
