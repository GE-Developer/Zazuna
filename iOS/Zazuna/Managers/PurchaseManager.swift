//
//  PurchaseManager.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class PurchaseManager {
    var testTier: PremiumTier? {
        didSet { storeTestTier() }
    }
    
    var tier: PremiumTier {
        testTier ?? (store.tier > .free ? store.tier : giftTier)
    }
    
    var isPremium: Bool {
        tier >= .premium
    }
    
    var isUltra: Bool {
        tier >= .ultra
    }
    
    var isGiftActive: Bool {
        isGifted && store.tier == .free
    }
    
    var canPurchase: Bool {
        testTier != nil || !isGiftActive
    }
    
    var premiumUntil: Date? {
        guard isPremium, testTier == nil, store.tier > .free else { return nil }
        return store.premiumUntil
    }
    
    var state: PremiumState? {
        if store.tier > .free { return store.state }
        return isGifted ? .gift(until: nil) : nil
    }
    
    var isResolved: Bool {
        isStoreResolved && isGrantResolved
    }
    
    private(set) var store = PremiumStatus.free
    private(set) var isStoreResolved = false
    private(set) var isGrantResolved = false
    private(set) var isGifted = false
    
    private var giftTier: PremiumTier {
        isGifted ? .premium : .free
    }
    
    private let defaults: UserDefaults
    private let testKey = AppStorageKey.testTier.key
    
    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        testTier = (defaults.object(forKey: testKey) as? Int).flatMap { PremiumTier(rawValue: $0) }
    }
    
    func applyStore(_ status: PremiumStatus) {
        if store != status {
            store = status
        }
        isStoreResolved = true
    }
    
    func resetStore() {
        store = .free
        isStoreResolved = false
    }
    
    func applyGift(_ isGifted: Bool, isResolved: Bool) {
        if self.isGifted != isGifted {
            self.isGifted = isGifted
        }
        isGrantResolved = isResolved
    }
    
    private func storeTestTier() {
        if let testTier {
            defaults.set(testTier.rawValue, forKey: testKey)
        } else {
            defaults.removeObject(forKey: testKey)
        }
    }
}

// MARK: - Shared
extension PurchaseManager {
    static var shared: PurchaseManager {
        AppDependencies.scoped?.purchases ?? live
    }
    
    private static let live = PurchaseManager()
}
