//
//  StoreManager.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation
import RevenueCat

@MainActor
@Observable
final class StoreManager {
    private(set) var options: [PaywallOption] = []
    private(set) var isLoadingOptions = false
    
    private var packages: [PremiumProduct: Package] = [:]
    private var expectedUserID: String?
    private var queue: Task<Void, Never>?
    private var observeTask: Task<Void, Never>?
    private var expiryTask: Task<Void, Never>?
    private var retryDelay: TimeInterval = 60
    
    static let shared = StoreManager()
    
    private let purchases = PurchaseManager.shared
    private let defaults = UserDefaults.standard
    private let apiKey = Plist.get(.revenueCatAPIKey)
    private let ownerKey = AppStorageKey.ownerUserID.key
    private let premiumID = "premium"
    private let ultraID = "ultra"
    private let expiryDelay: TimeInterval = 5
    private let shortestRetry: TimeInterval = 60
    private let longestRetry: TimeInterval = 900
    
    private init() {}
}

// MARK: - Identity
extension StoreManager {
    func configure() {
        guard !apiKey.isEmpty, !Purchases.isConfigured else { return }
        
        #if DEBUG
        Purchases.logLevel = .debug
        #else
        Purchases.logLevel = .warn
        #endif
        
        Purchases.configure(withAPIKey: apiKey)
        seedFromCache()
        observe()
        NetworkMonitor.shared.onReconnect { [weak self] in
            self?.retryIdentity()
        }
    }
    
    func logIn(userID: UUID) {
        let id = Self.appUserID(userID)
        
        if expectedUserID != id {
            expectedUserID = id
            expiryTask?.cancel()
            purchases.resetStore()
        }
        
        guard Purchases.isConfigured else { return }
        run { await self.identify(id) }
    }
    
    func forgetUser() {
        expectedUserID = nil
        expiryTask?.cancel()
        purchases.resetStore()
    }
    
    func accountDeleted(userID: UUID) {
        forget(deleted: Self.appUserID(userID))
    }
    
    func ownerDeleted() {
        guard let owner = defaults.string(forKey: ownerKey) else { return }
        forget(deleted: owner)
    }
    
    func retryIdentity() {
        guard Purchases.isConfigured, let id = expectedUserID else { return }
        guard Purchases.shared.appUserID != id || !purchases.isStoreResolved else { return }
        run { await self.identify(id) }
    }
    
    private func identify(_ id: String) async {
        guard expectedUserID == id else { return }
        
        do {
            let info: CustomerInfo
            if Purchases.shared.appUserID == id {
                info = try await Purchases.shared.customerInfo()
            } else {
                info = try await Purchases.shared.logIn(id).customerInfo
            }
            apply(info, for: id)
        } catch {
            Log.purchases.failure("Store account not connected", error)
            guard Purchases.shared.appUserID == id, let cached = Purchases.shared.cachedCustomerInfo else { return }
            apply(cached, for: id)
        }
    }
    
    private func forget(deleted id: String) {
        forgetUser()
        guard Purchases.isConfigured else { return }
        
        run {
            guard Purchases.shared.appUserID == id, !Purchases.shared.isAnonymous else { return }
            await Log.purchases.attempt("Store account not closed") { try await Purchases.shared.logOut() }
        }
    }
    
    private func ensureIdentity(_ id: String) async throws {
        guard Purchases.shared.appUserID != id else { return }
        let info = try await Purchases.shared.logIn(id).customerInfo
        apply(info, for: id)
    }
    
    private func seedFromCache() {
        guard
            let owner = defaults.string(forKey: ownerKey),
            Purchases.shared.appUserID == owner,
            let info = Purchases.shared.cachedCustomerInfo
        else { return }
        
        expectedUserID = owner
        apply(info, for: owner)
    }
    
    private static func appUserID(_ userID: UUID) -> String {
        userID.uuidString.lowercased()
    }
}

// MARK: - Status
extension StoreManager {
    func refresh() async {
        guard Purchases.isConfigured, let id = expectedUserID else { return }
        
        await run {
            guard self.expectedUserID == id, Purchases.shared.appUserID == id else { return }
            let info = await Log.purchases.attempt("Purchases not refreshed") {
                try await Purchases.shared.customerInfo(fetchPolicy: .fetchCurrent)
            }
            guard let info else { return }
            self.apply(info, for: id)
        }.value
    }
    
    private func observe() {
        guard observeTask == nil else { return }
        
        observeTask = Task { [weak self] in
            for await info in Purchases.shared.customerInfoStream {
                guard let self else { return }
                apply(info, for: Purchases.shared.appUserID)
            }
        }
    }
    
    private func apply(_ info: CustomerInfo, for id: String) {
        guard expectedUserID == id else { return }
        
        let status = status(of: info, isSandbox: Purchases.shared.isSandbox)
        purchases.applyStore(status)
        scheduleExpiry(status.nextChange)
    }
    
    private func status(of info: CustomerInfo, isSandbox: Bool) -> PremiumStatus {
        let now = Date.now
        let active = info.entitlements.activeInCurrentEnvironment
        let lifetime = PremiumProduct.premiumLifetime.rawValue
        let grace = { (product: String) in info.subscriptionsByProductIdentifier[product]?.gracePeriodExpiresDate }
        
        let access = [(premiumID, PremiumTier.premium), (ultraID, PremiumTier.ultra)].compactMap { id, tier in
            active[id].map { entitlement in
                StoreAccess(
                    tier: tier,
                    expiresAt: Self.later(entitlement.expirationDate, grace(entitlement.productIdentifier)),
                    willRenew: entitlement.willRenew
                )
            }
        }
        
        let subscriptions = info.subscriptionsByProductIdentifier.values
            .filter { $0.isSandbox == isSandbox && $0.refundedAt == nil }
            .filter { $0.isActive || ($0.gracePeriodExpiresDate ?? .distantPast) > now }
            .compactMap { subscription in
                PremiumProduct(productID: subscription.productIdentifier).map { product in
                    StoreSubscription(
                        product: product,
                        expiresAt: Self.later(subscription.expiresDate, subscription.gracePeriodExpiresDate),
                        willRenew: subscription.willRenew,
                        isFamilyShared: subscription.ownershipType == .familyShared,
                        isTrial: subscription.periodType == .trial,
                        hasBillingIssue: subscription.billingIssuesDetectedAt != nil
                    )
                }
            }
            .sorted { $0.product.rawValue < $1.product.rawValue }
        
        let ownsLifetime = active[premiumID].map { entitlement in
            entitlement.productIdentifier == lifetime
                || entitlement.expirationDate == nil && info.nonSubscriptions.contains { $0.productIdentifier == lifetime && $0.isSandbox == isSandbox }
        } ?? false
        
        return PremiumStatus(access: access, subscriptions: subscriptions, ownsLifetime: ownsLifetime)
    }
    
    private func scheduleExpiry(_ date: Date?) {
        expiryTask?.cancel()
        
        guard let date else {
            retryDelay = shortestRetry
            return
        }
        
        let wait: TimeInterval
        if date > .now {
            wait = date.timeIntervalSinceNow + expiryDelay
            retryDelay = shortestRetry
        } else {
            wait = retryDelay
            retryDelay = min(retryDelay * 2, longestRetry)
        }
        
        expiryTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(wait))
            guard !Task.isCancelled, let self else { return }
            await refresh()
            guard !Task.isCancelled else { return }
            scheduleExpiry(date)
        }
    }
    
    nonisolated private static func later(_ date: Date?, _ other: Date?) -> Date? {
        date.map { max($0, other ?? $0) }
    }
}

// MARK: - Purchasing
extension StoreManager {
    func showManageSubscriptions() async -> Bool {
        guard Purchases.isConfigured else { return false }
        
        do {
            try await Purchases.shared.showManageSubscriptions()
            return true
        } catch {
            Log.purchases.failure("Subscriptions page not opened", error)
            return false
        }
    }
    
    func loadOptions() async {
        guard Purchases.isConfigured, !isLoadingOptions else { return }
        
        isLoadingOptions = true
        defer { isLoadingOptions = false }
        
        do {
            guard let offering = try await Purchases.shared.offerings().current else { return }
            
            var found: [(product: PremiumProduct, package: Package)] = []
            for package in offering.availablePackages {
                guard
                    let product = PremiumProduct(productID: package.storeProduct.productIdentifier),
                    !found.contains(where: { $0.product == product })
                else { continue }
                found.append((product, package))
            }
            
            let trials = found
                .filter { $0.package.storeProduct.introductoryDiscount?.paymentMode == .freeTrial }
                .map(\.product.rawValue)
            let eligibility = trials.isEmpty ? [:] : await Purchases.shared.checkTrialOrIntroDiscountEligibility(productIdentifiers: trials)
            
            packages = Dictionary(found.map { ($0.product, $0.package) }, uniquingKeysWith: { first, _ in first })
            options = found.map { item in
                Self.option(item.product, item.package.storeProduct, isTrialEligible: eligibility[item.product.rawValue]?.status == .eligible)
            }
        } catch {
            Log.purchases.failure("Prices not loaded", error)
        }
    }
    
    func purchase(_ product: PremiumProduct) async throws(PurchaseError) -> PurchaseOutcome {
        guard Purchases.isConfigured, let id = expectedUserID, let package = packages[product] else { throw .unavailable }
        
        let result = await run { () -> Result<PurchaseOutcome, PurchaseError> in
            guard self.expectedUserID == id else { return .failure(.unavailable) }
            
            do {
                try await self.ensureIdentity(id)
                let data = try await Purchases.shared.purchase(package: package)
                self.apply(data.customerInfo, for: id)
                return .success(data.userCancelled ? .cancelled : .success)
            } catch {
                switch error as? ErrorCode {
                case .purchaseCancelledError: return .success(.cancelled)
                case .paymentPendingError: return .success(.pending)
                default:
                    Log.purchases.failure("Purchase failed", error)
                    return .failure(Self.failure(of: error))
                }
            }
        }.value
        
        return try result.get()
    }
    
    func restore() async throws(PurchaseError) -> RestoreOutcome {
        guard Purchases.isConfigured, let id = expectedUserID else { throw .unavailable }
        
        let result = await run { () -> Result<RestoreOutcome, PurchaseError> in
            guard self.expectedUserID == id else { return .failure(.unavailable) }
            
            do {
                try await self.ensureIdentity(id)
                let info = try await Purchases.shared.restorePurchases()
                self.apply(info, for: id)
                return .success(self.purchases.store.tier > .free ? .restored : .nothing)
            } catch {
                guard (error as? ErrorCode) != .purchaseCancelledError else { return .success(.cancelled) }
                Log.purchases.failure("Purchases not restored", error)
                return .failure(Self.failure(of: error))
            }
        }.value
        
        return try result.get()
    }
    
    private static func option(_ product: PremiumProduct, _ storeProduct: StoreProduct, isTrialEligible: Bool) -> PaywallOption {
        PaywallOption(
            product: product,
            price: storeProduct.localizedPriceString,
            amount: storeProduct.price,
            monthlyPrice: product.period == .year ? storeProduct.localizedPricePerMonth : nil,
            trialDays: isTrialEligible ? storeProduct.introductoryDiscount.flatMap { trialDays($0) } : nil
        )
    }
    
    nonisolated private static func trialDays(_ discount: StoreProductDiscount) -> Int? {
        guard discount.paymentMode == .freeTrial else { return nil }
        
        let period = discount.subscriptionPeriod
        let days = switch period.unit {
        case .day: period.value
        case .week: period.value * 7
        case .month: period.value * 30
        case .year: period.value * 365
        }
        return days * max(discount.numberOfPeriods, 1)
    }
    
    private static func failure(of error: any Error) -> PurchaseError {
        guard let code = error as? ErrorCode else {
            return error is URLError ? .network : .unknown
        }
        
        switch code {
        case .networkError, .offlineConnectionError: return .network
        case .purchaseNotAllowedError, .purchaseInvalidError: return .notAllowed
        case .receiptAlreadyInUseError, .receiptInUseByOtherSubscriberError: return .otherAccount
        case .productAlreadyPurchasedError: return .alreadyOwned
        case .productNotAvailableForPurchaseError, .configurationError, .invalidCredentialsError: return .unavailable
        default: return .unknown
        }
    }
}

// MARK: - Queue
extension StoreManager {
    @discardableResult
    private func run<Value: Sendable>(_ operation: @escaping @MainActor @Sendable () async -> Value) -> Task<Value, Never> {
        let previous = queue
        let task = Task { @MainActor in
            await previous?.value
            return await operation()
        }
        queue = Task { _ = await task.value }
        return task
    }
}
