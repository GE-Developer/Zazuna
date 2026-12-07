//
//  PaywallViewModel.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation
import StoreKit

@MainActor
@Observable
final class PaywallViewModel {
    var selection = PremiumProduct.lifetime
    var alertMessage = ""
    var isShowingAlert = false
    var isRetrying = false
    
    var title: String {
        L10n("Paywall.title")
    }
    
    var lifetimeTitle: String {
        L10n("Paywall.plan.lifetime")
    }
    
    var lifetimeBadge: String {
        L10n("Paywall.plan.lifetime.badge")
    }
    
    var monthlyTitle: String {
        L10n("Paywall.plan.monthly")
    }
    
    var monthlyMessage: String {
        L10n("Paywall.plan.monthly.message")
    }
    
    var lifetimeMessage: String {
        L10n("Paywall.plan.lifetime.message")
    }
    
    var unavailableTitle: String {
        L10n("Paywall.unavailable")
    }
    
    var retryTitle: String {
        L10n("Paywall.retry")
    }
    
    var restoreTitle: String {
        L10n("Paywall.restore")
    }
    
    var privacyTitle: String {
        L10n("About.privacy")
    }
    
    var termsTitle: String {
        L10n("Paywall.terms")
    }
    
    var doneTitle: String {
        L10n("Paywall.done")
    }
    
    var doneMessage: String {
        L10n("Paywall.done.message")
    }
    
    var closeTitle: String {
        L10n("Settings.close")
    }
    
    var okTitle: String {
        L10n("Payments.Action.ok")
    }
    
    var plans: [PremiumPlan] {
        purchases.plans
    }
    
    var shownKinds: [PremiumProduct] {
        isLoading ? PremiumProduct.allCases : plans.map(\.kind)
    }
    
    var isPremium: Bool {
        purchases.isPremium
    }
    
    var isLoading: Bool {
        plans.isEmpty && !isUnavailable
    }
    
    var isUnavailable: Bool {
        plans.isEmpty && didAskForPlans && (isRetrying || !purchases.isLoadingPlans)
    }
    
    var buyTitle: String {
        guard !purchases.isAwaitingApproval else { return L10n("Paywall.buy.pending") }
        guard let plan = selectedPlan else { return L10n("Paywall.buy.loading") }
        
        return switch plan.kind {
        case .lifetime: String(format: L10n("Paywall.buy.lifetime"), plan.price)
        case .monthly: String(format: L10n("Paywall.buy.monthly"), plan.price)
        }
    }
    
    var buyNote: String {
        selection == .lifetime ? L10n("Paywall.note.lifetime") : L10n("Paywall.note.monthly")
    }
    
    var canBuy: Bool {
        selectedPlan != nil && !isPurchasing && !purchases.isAwaitingApproval
    }
    
    var yearlyText: String? {
        guard reason != .assetLimit, reason != .debtLimit, reason != .locked else { return nil }
        
        let payments = store.payments.filter { !$0.isArchived }
        let summary = totals.summary(of: payments, mode: .timeAdjusted, period: .year, today: .now) {
            currency.convertToBase($0, from: $1)
        }
        
        guard summary.amount > 0 else { return nil }
        return String(format: L10n("Paywall.yearly"), money.strings(summary.amount, code: currency.baseCode).rounded)
    }
    
    var savingText: String? {
        guard
            let lifetime = plans.first(where: { $0.kind == .lifetime })?.product.price,
            let monthly = plans.first(where: { $0.kind == .monthly })?.product.price,
            monthly > 0
        else { return nil }
        
        let months = NSDecimalNumber(decimal: lifetime / monthly).doubleValue.rounded()
        return String(format: L10n("Paywall.plan.lifetime.saving"), Int(months))
    }
    
    private(set) var isPurchasing = false
    private(set) var isDone = false
    
    private var didAskForPlans = false
    
    private var selectedPlan: PremiumPlan? {
        plans.first { $0.kind == selection }
    }
    
    private var money: MoneyFormatter {
        Formatters.current.money
    }
    
    let reason: PaywallReason
    let benefits = PremiumBenefit.allCases
    let termsURL = AppLink.terms.url
    let privacyURL = AppLink.privacy.url
    
    private static let pricePlaceholder = "00.00"
    private let purchases = PurchaseManager.shared
    private let store = PaymentStore.shared
    private let currency = CurrencyManager.shared
    private let haptics = HapticsManager.shared
    private let totals = TotalsCalculator()
    private let minimumRetry = Duration.milliseconds(800)
    
    init(reason: PaywallReason) {
        self.reason = reason
    }
    
    func load() async {
        await purchases.loadPlans()
        didAskForPlans = true
        
        if let first = plans.first, selectedPlan == nil {
            selection = first.kind
        }
    }
    
    func retry() async {
        guard !isRetrying else { return }
        
        isRetrying = true
        let started = ContinuousClock.now
        await load()
        
        let elapsed = ContinuousClock.now - started
        if elapsed < minimumRetry {
            try? await Task.sleep(for: minimumRetry - elapsed)
        }
        
        isRetrying = false
        
        if plans.isEmpty {
            haptics.notification(type: .error)
        }
    }
    
    func select(_ kind: PremiumProduct) {
        guard selection != kind else { return }
        
        selection = kind
        haptics.selectionChanged()
    }
    
    func message(for kind: PremiumProduct) -> String {
        kind == .lifetime ? savingText ?? lifetimeMessage : monthlyMessage
    }
    
    func title(for kind: PremiumProduct) -> String {
        kind == .lifetime ? lifetimeTitle : monthlyTitle
    }
    
    func price(of kind: PremiumProduct) -> String {
        guard let price = plans.first(where: { $0.kind == kind })?.price else { return Self.pricePlaceholder }
        return kind == .monthly ? String(format: L10n("Paywall.plan.monthly.price"), price) : price
    }
    
    func buy() async {
        guard let plan = selectedPlan, !isPurchasing else { return }
        
        isPurchasing = true
        defer { isPurchasing = false }
        
        do {
            switch try await purchases.purchase(plan) {
            case .success: finish()
            case .pending: show(L10n("Paywall.pending"))
            case .cancelled: break
            }
        } catch {
            fail(L10n("Paywall.error"))
        }
    }
    
    func restore() async {
        guard !isPurchasing else { return }
        
        isPurchasing = true
        defer { isPurchasing = false }
        
        do {
            if try await purchases.restore() {
                finish()
            } else {
                show(L10n("Paywall.restore.nothing"))
            }
        } catch StoreKitError.userCancelled {
            return
        } catch {
            fail(L10n("Paywall.restore.error"))
        }
    }
    
    func premiumChanged() {
        if purchases.isPremium {
            finish()
        }
    }
    
    private func finish() {
        guard !isDone else { return }
        
        haptics.notification(type: .success)
        isDone = true
    }
    
    private func fail(_ message: String) {
        haptics.notification(type: .error)
        show(message)
    }
    
    private func show(_ message: String) {
        alertMessage = message
        isShowingAlert = true
    }
}
