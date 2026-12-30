//
//  PremiumStatusTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
struct PremiumStatusTests {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)
    
    @Test func nothingBoughtIsFree() {
        let status = PremiumStatus.free
        
        #expect(status.tier == .free)
        #expect(status.state == nil)
        #expect(status.premiumUntil == nil)
        #expect(!status.hasOwnSubscription)
    }
    
    @Test func renewingPremiumHasNoEndDate() {
        let status = status([sub(.premiumMonthly, days: 20)], access: [.premium])
        
        #expect(status.tier == .premium)
        #expect(status.state == .renewing(.month))
        #expect(status.premiumUntil == nil)
        #expect(status.hasOwnSubscription)
        #expect(status.ownsPremiumSubscription)
    }
    
    @Test func cancelledSubscriptionEndsOnItsDate() {
        let end = day(12)
        let status = status([sub(.premiumYearly, end: end, renews: false)], access: [.premium], accessEnd: end)
        
        #expect(status.state == .ending(end))
        #expect(status.premiumUntil == end)
    }
    
    @Test func ultraBeatsPremiumAndKeepsTheUltraState() {
        let status = status([sub(.ultraYearly, days: 300)], access: [.premium, .ultra])
        
        #expect(status.tier == .ultra)
        #expect(status.subscription?.product == .ultraYearly)
        #expect(status.state == .renewing(.year))
    }
    
    @Test func trialShowsItsEnd() {
        let end = day(3)
        let status = status([sub(.ultraMonthly, end: end, trial: true)], access: [.premium, .ultra])
        
        #expect(status.state == .trial(until: end))
        #expect(status.premiumUntil == nil)
    }
    
    @Test func cancelledTrialStillEndsWithTheTrial() {
        let end = day(3)
        let status = status([sub(.ultraMonthly, end: end, renews: false, trial: true)], access: [.premium, .ultra], accessEnd: end)
        
        #expect(status.state == .trial(until: end))
        #expect(status.premiumUntil == end)
    }
    
    @Test func billingIssueIsShown() {
        let status = status([sub(.premiumMonthly, days: 5, billing: true)], access: [.premium])
        
        #expect(status.state == .paymentIssue)
    }
    
    @Test func familySharedUltraCannotBeManaged() {
        let status = status([sub(.ultraYearly, days: 100, family: true)], access: [.premium, .ultra])
        
        #expect(status.tier == .ultra)
        #expect(status.state == .familyShared)
        #expect(!status.hasOwnSubscription)
    }
    
    @Test func ownSubscriptionWinsOverAFamilyOneOfTheSameTier() {
        let status = status([sub(.ultraYearly, days: 100, family: true), sub(.ultraMonthly, days: 10)], access: [.premium, .ultra])
        
        #expect(status.subscription?.product == .ultraMonthly)
        #expect(status.state == .renewing(.month))
    }
    
    @Test func lifetimeNeverEnds() {
        let status = status([], access: [.premium], lifetime: true)
        
        #expect(status.tier == .premium)
        #expect(status.state == .lifetime)
        #expect(status.premiumUntil == nil)
        #expect(!status.hasDoublePremium)
    }
    
    @Test func lifetimeWithARenewingPremiumSubscriptionWarns() {
        let status = status([sub(.premiumMonthly, days: 10)], access: [.premium], lifetime: true)
        
        #expect(status.state == .lifetime)
        #expect(status.hasDoublePremium)
    }
    
    @Test func lifetimeWithACancelledSubscriptionDoesNotWarn() {
        let status = status([sub(.premiumMonthly, end: day(10), renews: false)], access: [.premium], lifetime: true)
        
        #expect(!status.hasDoublePremium)
    }
    
    @Test func lifetimeWithUltraKeepsPremiumAfterwards() {
        let status = status([sub(.ultraMonthly, end: day(10), renews: false)], access: [.premium, .ultra], lifetime: true)
        
        #expect(status.tier == .ultra)
        #expect(!status.hasDoublePremium)
        #expect(status.keepsLifetimeAfterUltra)
        #expect(status.premiumUntil == nil)
    }
    
    @Test func familyUltraWithOwnPremiumWarns() {
        let status = status([sub(.ultraYearly, days: 100, family: true), sub(.premiumMonthly, days: 10)], access: [.premium, .ultra])
        
        #expect(status.hasFamilyDouble)
        #expect(!status.hasDoublePremium)
    }
    
    @Test func grantWithoutProductIsAGift() {
        let end = day(30)
        let status = status([], access: [.premium], accessEnd: end)
        
        #expect(status.state == .gift(until: end))
        #expect(status.premiumUntil == end)
    }
    
    @Test func nextChangeIsTheEarliestEndThatWillNotRenew() {
        let renewing = status([sub(.premiumMonthly, days: 5)], access: [.premium])
        let ending = status([sub(.ultraMonthly, end: day(4), renews: false)], access: [.premium, .ultra], accessEnd: day(4))
        let lifetimeAndEndingUltra = status([sub(.ultraMonthly, end: day(9), renews: false)], access: [.ultra], accessEnd: day(9), lifetime: true)
        
        #expect(renewing.nextChange == nil)
        #expect(ending.nextChange == day(4))
        #expect(lifetimeAndEndingUltra.nextChange == day(9))
        #expect(lifetimeAndEndingUltra.premiumUntil == nil)
    }
    
    @Test func subscriptionWithoutAccessGivesNoTier() {
        let status = status([sub(.ultraMonthly, days: 5)], access: [])
        
        #expect(status.tier == .free)
        #expect(status.state == nil)
    }
    
    @Test func giftNeverExtendsAPaidSubscription() {
        let purchases = PurchaseManager(defaults: TestPlace.defaults())
        let storeEnd = Date.now.addingTimeInterval(86_400 * 2)
        
        purchases.applyStore(status([sub(.premiumMonthly, end: storeEnd, renews: false)], access: [.premium], accessEnd: storeEnd))
        purchases.applyGift(true, isResolved: true)
        
        #expect(purchases.state == .ending(storeEnd))
        #expect(purchases.premiumUntil == storeEnd)
        #expect(purchases.canPurchase)
    }
    
    @Test func grantWithoutEndKeepsPremiumOpen() {
        let status = status([sub(.premiumMonthly, end: day(5), renews: false)], access: [.premium])
        
        #expect(status.premiumUntil == nil)
    }
    
    @Test func purchaseWinsOverGiftAndGiftBlocksBuying() {
        let purchases = PurchaseManager(defaults: TestPlace.defaults())
        let storeEnd = Date.now.addingTimeInterval(86_400 * 5)
        
        #expect(!purchases.isResolved)
        purchases.applyGift(true, isResolved: true)
        #expect(!purchases.isResolved)
        #expect(purchases.tier == .premium)
        #expect(purchases.isGiftActive)
        #expect(!purchases.canPurchase)
        #expect(purchases.state == .gift(until: nil))
        #expect(purchases.premiumUntil == nil)
        
        purchases.applyStore(status([sub(.ultraMonthly, end: storeEnd, renews: false)], access: [.premium, .ultra], accessEnd: storeEnd))
        #expect(purchases.isResolved)
        #expect(purchases.tier == .ultra)
        #expect(!purchases.isGiftActive)
        #expect(purchases.canPurchase)
        #expect(purchases.state == .ending(storeEnd))
        #expect(purchases.premiumUntil == storeEnd)
        
        purchases.resetStore()
        #expect(purchases.tier == .premium)
        #expect(!purchases.canPurchase)
        
        purchases.applyGift(false, isResolved: true)
        #expect(purchases.tier == .free)
        #expect(purchases.state == nil)
        #expect(purchases.canPurchase)
        
        purchases.applyGift(true, isResolved: true)
        purchases.testTier = .free
        #expect(!purchases.isPremium)
        #expect(purchases.canPurchase)
    }
    
    private func status(_ subscriptions: [StoreSubscription], access tiers: [PremiumTier], accessEnd: Date? = nil, lifetime: Bool = false) -> PremiumStatus {
        let access = tiers.map { StoreAccess(tier: $0, expiresAt: accessEnd, willRenew: subscriptions.contains(where: \.willRenew)) }
        return PremiumStatus(access: access, subscriptions: subscriptions, ownsLifetime: lifetime)
    }
    
    private func sub(_ product: PremiumProduct, days: Int, family: Bool = false, billing: Bool = false) -> StoreSubscription {
        sub(product, end: day(days), family: family, billing: billing)
    }
    
    private func sub(_ product: PremiumProduct, end: Date, renews: Bool = true, trial: Bool = false, family: Bool = false, billing: Bool = false) -> StoreSubscription {
        StoreSubscription(product: product, expiresAt: end, willRenew: renews, isFamilyShared: family, isTrial: trial, hasBillingIssue: billing)
    }
    
    private func day(_ days: Int) -> Date {
        now.addingTimeInterval(Double(days) * 86_400)
    }
}
