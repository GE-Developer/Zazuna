//
//  PremiumStatus.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct PremiumStatus: Equatable, Sendable {
    var tier: PremiumTier {
        let tiers = access.map(\.tier) + (ownsLifetime ? [.premium] : [])
        return tiers.max() ?? .free
    }
    
    var subscription: StoreSubscription? {
        subscriptions.max { Self.rank($0) < Self.rank($1) }
    }
    
    var state: PremiumState? {
        switch tier {
        case .free: nil
        case .premium where ownsLifetime: .lifetime
        case .premium, .ultra: subscription.map { Self.state(of: $0) } ?? .gift(until: access.first { $0.tier == tier }?.expiresAt)
        }
    }
    
    var premiumUntil: Date? {
        guard tier >= .premium, !ownsLifetime, !subscriptions.contains(where: \.willRenew) else { return nil }
        guard !access.contains(where: { $0.expiresAt == nil || $0.willRenew }) else { return nil }
        return (access.compactMap(\.expiresAt) + subscriptions.compactMap(\.expiresAt)).max()
    }
    
    var nextChange: Date? {
        let ends = access.filter { !$0.willRenew }.compactMap(\.expiresAt) + subscriptions.filter { !$0.willRenew }.compactMap(\.expiresAt)
        return ends.min()
    }
    
    var hasOwnSubscription: Bool {
        subscriptions.contains { !$0.isFamilyShared }
    }
    
    var ownsPremiumSubscription: Bool {
        subscriptions.contains { !$0.isFamilyShared && $0.product.tier == .premium }
    }
    
    var hasDoublePremium: Bool {
        ownsLifetime && renewsOwnPremium
    }
    
    var hasFamilyDouble: Bool {
        !ownsLifetime && renewsOwnPremium && subscriptions.contains { $0.isFamilyShared && $0.product.tier == .ultra }
    }
    
    var keepsLifetimeAfterUltra: Bool {
        ownsLifetime && tier == .ultra
    }
    
    private var renewsOwnPremium: Bool {
        subscriptions.contains { !$0.isFamilyShared && $0.willRenew && $0.product.tier == .premium }
    }
    
    static let free = PremiumStatus(access: [], subscriptions: [], ownsLifetime: false)
    
    let access: [StoreAccess]
    let subscriptions: [StoreSubscription]
    let ownsLifetime: Bool
    
    private static func rank(_ subscription: StoreSubscription) -> (Int, Int, Date) {
        (subscription.product.tier.rawValue, subscription.isFamilyShared ? 0 : 1, subscription.expiresAt ?? .distantFuture)
    }
    
    private static func state(of subscription: StoreSubscription) -> PremiumState {
        if subscription.isFamilyShared { return .familyShared }
        if subscription.hasBillingIssue { return .paymentIssue }
        guard let end = subscription.expiresAt else { return .renewing(subscription.product.period) }
        if subscription.isTrial { return .trial(until: end) }
        return subscription.willRenew ? .renewing(subscription.product.period) : .ending(end)
    }
}
