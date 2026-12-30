//
//  PremiumProductTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

struct PremiumProductTests {
    @Test func premiumProductsMatchAppStoreConnect() {
        #expect(PremiumProduct.premiumMonthly.id == "zazuna.premium.monthly")
        #expect(PremiumProduct.premiumYearly.id == "zazuna.premium.yearly")
        #expect(PremiumProduct.premiumLifetime.id == "zazuna.premium.lifetime")
        #expect(PremiumProduct.ultraMonthly.id == "zazuna.ultra.monthly")
        #expect(PremiumProduct.ultraYearly.id == "zazuna.ultra.yearly")
        #expect(PremiumProduct.allCases.count == 5)
        #expect(PremiumProduct.allCases.filter { $0.tier == .ultra } == [.ultraYearly, .ultraMonthly])
        #expect(PremiumProduct.allCases.filter { !$0.isSubscription } == [.premiumLifetime])
        #expect(PremiumProduct(productID: "zazuna.premium.monthly") == .premiumMonthly)
        #expect(PremiumProduct(productID: "zazuna.ultra.lifetime") == nil)
        #expect(PremiumProduct(productID: "unknown") == nil)
    }
}
