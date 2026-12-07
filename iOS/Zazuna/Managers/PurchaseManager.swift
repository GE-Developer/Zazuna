//
//  PurchaseManager.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation
import StoreKit

@MainActor
@Observable
final class PurchaseManager {
    var isTestPremium: Bool {
        didSet {
            defaults.set(isTestPremium, forKey: testKey)
            isPremium = !owned.isEmpty || isTestPremium || hasServerEntitlement
        }
    }
    
    private(set) var isPremium: Bool {
        didSet { defaults.set(isPremium, forKey: key) }
    }
    
    private(set) var premiumUntil: Date? {
        didSet { defaults.set(premiumUntil, forKey: untilKey) }
    }
    
    private(set) var owned: Set<PremiumProduct> = []
    private(set) var isSubscriptionRenewing = false
    private(set) var plans: [PremiumPlan] = []
    private(set) var isLoadingPlans = false
    private(set) var isAwaitingApproval = false
    private(set) var hasServerEntitlement = false
    
    private var purchased: [PremiumProduct: Date] = [:]
    private var startedGeneration = 0
    private var appliedGeneration = 0
    private var updates: Task<Void, Never>?
    private var statusUpdates: Task<Void, Never>?
    private var expiration: Task<Void, Never>?
    
    static let shared = PurchaseManager()
    
    private let defaults = UserDefaults.standard
    private let key = AppStorageKey.isPremium.key
    private let untilKey = AppStorageKey.premiumUntil.key
    private let testKey = AppStorageKey.isTestPremium.key
    private let expirationDelay: TimeInterval = 5
    private let expiredRetry: TimeInterval = 60
    
    private init() {
        isTestPremium = defaults.bool(forKey: testKey)
        isPremium = defaults.bool(forKey: key)
        premiumUntil = defaults.object(forKey: untilKey) as? Date
    }
    
    func applyServerEntitlement(_ isActive: Bool) {
        hasServerEntitlement = isActive
        isPremium = !owned.isEmpty || isTestPremium || isActive
    }
    
    func start() async {
        listenForUpdates()
        await refreshOwned()
        await loadPlans()
    }
    
    func refreshOwned() async {
        startedGeneration += 1
        let generation = startedGeneration
        
        var entitled: Set<PremiumProduct> = []
        var end: Date?
        var isRenewing = false
        
        for await result in Transaction.currentEntitlements {
            guard
                let transaction = try? result.payloadValue,
                transaction.revocationDate == nil,
                let product = PremiumProduct(productID: transaction.productID)
            else { continue }
            
            entitled.insert(product)
            
            if product == .monthly {
                let renewal = await renewal(of: transaction)
                end = renewal.end
                isRenewing = renewal.isRenewing
            }
        }
        
        guard !Task.isCancelled, generation > appliedGeneration else { return }
        
        appliedGeneration = generation
        purchased = purchased.filter { !entitled.contains($0.key) && $0.value > .now }
        apply(owned: entitled.union(purchased.keys), end: end, isRenewing: isRenewing)
    }
    
    func loadPlans() async {
        guard plans.isEmpty, !isLoadingPlans else { return }
        
        isLoadingPlans = true
        defer { isLoadingPlans = false }
        
        let products = (try? await Product.products(for: PremiumProduct.allCases.map(\.id))) ?? []
        
        plans = PremiumProduct.allCases.compactMap { kind in
            products
                .first { $0.id == kind.id }
                .map { PremiumPlan(kind: kind, product: $0) }
        }
    }
    
    func purchase(_ plan: PremiumPlan) async throws -> PurchaseOutcome {
        await refreshOwned()
        guard !isPremium, !isAwaitingApproval else { return isPremium ? .success : .pending }
        
        switch try await plan.product.purchase() {
        case .success(let result):
            let transaction = try result.payloadValue
            await transaction.finish()
            grant(transaction)
            await refreshOwned()
            return .success
        case .pending:
            isAwaitingApproval = true
            return .pending
        case .userCancelled:
            return .cancelled
        @unknown default:
            return .cancelled
        }
    }
    
    func restore() async throws -> Bool {
        try await AppStore.sync()
        await refreshOwned()
        await resetApprovalIfNothingPending()
        return isPremium
    }
    
    func resetApprovalIfNothingPending() async {
        guard isAwaitingApproval else { return }
        
        for await result in Transaction.unfinished {
            if let transaction = try? result.payloadValue, PremiumProduct(productID: transaction.productID) != nil { return }
        }
        
        guard !Task.isCancelled else { return }
        isAwaitingApproval = false
    }
    
    private func grant(_ transaction: Transaction) {
        guard let product = PremiumProduct(productID: transaction.productID) else { return }
        
        purchased[product] = transaction.expirationDate ?? .distantFuture
        appliedGeneration = startedGeneration
        apply(owned: owned.union([product]), end: nil, isRenewing: product == .monthly || isSubscriptionRenewing)
    }
    
    private func revoke(_ transaction: Transaction) {
        guard transaction.revocationDate != nil, let product = PremiumProduct(productID: transaction.productID) else { return }
        purchased[product] = nil
    }
    
    private func apply(owned: Set<PremiumProduct>, end: Date?, isRenewing: Bool) {
        self.owned = owned
        isSubscriptionRenewing = owned.contains(.monthly) && isRenewing
        premiumUntil = owned.contains(.lifetime) ? nil : end
        isPremium = !owned.isEmpty || isTestPremium || hasServerEntitlement
        waitForExpiration()
    }
    
    private func renewal(of transaction: Transaction) async -> (end: Date?, isRenewing: Bool) {
        let info = try? await transaction.subscriptionStatus?.renewalInfo.payloadValue
        let isRenewing = info?.willAutoRenew == true
        return (end: isRenewing ? nil : transaction.expirationDate, isRenewing: isRenewing)
    }
    
    private func waitForExpiration() {
        expiration?.cancel()
        
        expiration = premiumUntil.map { date in
            Task {
                let wait = date > .now ? date.timeIntervalSinceNow + expirationDelay : expiredRetry
                try? await Task.sleep(for: .seconds(wait))
                guard !Task.isCancelled else { return }
                await refreshOwned()
            }
        }
    }
    
    private func listenForUpdates() {
        guard updates == nil else { return }
        
        updates = Task {
            for await result in Transaction.updates {
                guard let transaction = try? result.payloadValue else { continue }
                
                isAwaitingApproval = false
                revoke(transaction)
                await transaction.finish()
                await refreshOwned()
            }
        }
        
        statusUpdates = Task {
            for await _ in Product.SubscriptionInfo.Status.updates {
                await refreshOwned()
            }
        }
    }
}
