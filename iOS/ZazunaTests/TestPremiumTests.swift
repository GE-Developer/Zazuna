//
//  TestPremiumTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
struct TestPremiumTests {
    @Test func switchSetsEveryTierWithoutPurchase() {
        let defaults = TestPlace.defaults()
        let purchases = PurchaseManager(defaults: defaults)
        let key = AppStorageKey.testTier.key
        
        #expect(purchases.tier == .free)
        
        purchases.testTier = .ultra
        #expect(purchases.isPremium && purchases.isUltra)
        #expect(defaults.integer(forKey: key) == PremiumTier.ultra.rawValue)
        
        purchases.testTier = .premium
        #expect(purchases.isPremium && !purchases.isUltra)
        
        purchases.applyStore(PremiumStatus(access: [StoreAccess(tier: .premium, expiresAt: nil, willRenew: false)], subscriptions: [], ownsLifetime: true))
        purchases.testTier = .free
        #expect(!purchases.isPremium)
        #expect(purchases.store.tier == .premium)
        
        purchases.testTier = nil
        #expect(purchases.isPremium)
        #expect(defaults.object(forKey: key) == nil)
    }
}
