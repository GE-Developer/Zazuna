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
    @Test func switchTurnsPremiumOnAndOffWithoutPurchase() {
        let purchases = PurchaseManager.shared
        let defaults = UserDefaults.standard
        let key = AppStorageKey.isTestPremium.key
        let wasOn = purchases.isTestPremium
        defer { purchases.isTestPremium = wasOn }
        
        purchases.isTestPremium = true
        #expect(purchases.isPremium)
        #expect(defaults.bool(forKey: key))
        
        purchases.isTestPremium = false
        #expect(purchases.isPremium == !purchases.owned.isEmpty)
        #expect(!defaults.bool(forKey: key))
    }
}
