//
//  PaywallViewModel.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class PaywallViewModel {
    var alertMessage = ""
    var isShowingAlert = false
    var isRetrying = false
    
    var selectedTier: PremiumTier {
        get { shownTier }
        set {
            guard newValue != shownTier else { return }
            chosenTier = newValue
            haptics.play(.selection)
        }
    }
    
    var tier: PremiumTier {
        purchases.tier
    }
    
    var tiers: [PremiumTier] {
        catalog.tiers
    }
    
    var shownTier: PremiumTier {
        catalog.startTier(preferring: chosenTier) ?? chosenTier
    }
    
    var isUpgrade: Bool {
        catalog.isUpgrade
    }
    
    var showsTierPicker: Bool {
        !isUpgrade && tiers.count > 1
    }
    
    var cards: [PlanCardContent] {
        catalog.plans(for: shownTier).map { card(for: $0) }
    }
    
    var selection: PremiumProduct? {
        let plans = catalog.plans(for: shownTier).map(\.product)
        if let chosen = chosenPlans[shownTier], plans.contains(chosen) { return chosen }
        return catalog.defaultPlan(for: shownTier)
    }
    
    var isLoading: Bool {
        store.options.isEmpty && !isUnavailable
    }
    
    var isUnavailable: Bool {
        didLoad && (isRetrying || !store.isLoadingOptions) && liveCatalog.tiers.isEmpty
    }
    
    var headerTitle: String? {
        isUpgrade ? L10n("Paywall.title.ultra") : nil
    }
    
    var headerMessage: String {
        guard isUpgrade else { return reason.message }
        return purchases.store.ownsLifetime ? L10n("Paywall.message.ultra.lifetime") : L10n("Paywall.message.ultra")
    }
    
    var yearlyText: String? {
        guard !isUpgrade, reason != .assetLimit, reason != .debtLimit, reason != .locked else { return nil }
        
        let payments = paymentStore.payments.filter { !$0.isArchived }
        let summary = totals.summary(of: payments, mode: .timeAdjusted, period: .year, today: AppDependencies.now, convert: currency.conversion)
        
        guard summary.amount > 0 else { return nil }
        return String(format: L10n("Paywall.yearly"), money.strings(summary.amount, code: currency.baseCode).rounded)
    }
    
    var buyTitle: String {
        if isAwaitingApproval { return L10n("Paywall.buy.pending") }
        guard !isLoading, let option = selectedOption else { return L10n("Paywall.buy.loading") }
        return buyTitle(for: option)
    }
    
    var buyTitles: [String] {
        unique(allPlans.map { buyTitle(for: $0) } + [L10n("Paywall.buy.pending"), L10n("Paywall.buy.loading")])
    }
    
    var buyNote: String {
        guard !isLoading, let option = selectedOption else { return "" }
        return note(for: option)
    }
    
    var buyNotes: [String] {
        unique(allPlans.map { note(for: $0) })
    }
    
    var canBuy: Bool {
        purchases.canPurchase && !isLoading && selectedOption != nil && !isPurchasing && !isAwaitingApproval
    }
    
    var doneTitle: String {
        tier >= .ultra ? L10n("Paywall.done.ultra") : L10n("Paywall.done")
    }
    
    var everythingLabel: String {
        benefits.map(\.title).formatted(.list(type: .and).locale(language.locale))
    }
    
    private(set) var isPurchasing = false
    private(set) var isDone = false
    private(set) var isAwaitingApproval = false
    
    private var chosenTier: PremiumTier
    private var chosenPlans: [PremiumTier: PremiumProduct] = [:]
    private var didLoad = false
    private var isWaitingForUnlock = false
    
    private var liveCatalog: PaywallCatalog {
        PaywallCatalog(options: purchases.canPurchase ? store.options : [], tier: purchases.tier)
    }
    
    private var catalog: PaywallCatalog {
        isLoading ? PaywallCatalog(options: Self.placeholders, tier: purchases.tier) : liveCatalog
    }
    
    private var allPlans: [PaywallOption] {
        catalog.tiers.flatMap { catalog.plans(for: $0) }
    }
    
    private var selectedOption: PaywallOption? {
        selection.flatMap { catalog.option($0) }
    }
    
    private var money: MoneyFormatter {
        Formatters.current.money
    }
    
    let reason: PaywallReason
    let benefits = PremiumBenefit.allCases
    let termsURL = AppLink.terms.url
    let privacyURL = AppLink.privacy.url
    let tierPickerTitle = L10n("Paywall.tier.title")
    let everythingTitle = L10n("Paywall.ultra.everything")
    let familyTitle = L10n("Paywall.ultra.family")
    let familyMessage = L10n("Paywall.ultra.family.message")
    let unavailableTitle = L10n("Paywall.unavailable")
    let restoreTitle = L10n("Paywall.restore")
    let privacyTitle = L10n("About.privacy")
    let termsTitle = L10n("Paywall.terms")
    let doneMessage = L10n("Paywall.done.message")
    let titles = CommonTitles()
    
    private static let pricePlaceholder = "00.00"
    private static let placeholders = PremiumProduct.allCases.map { product in
        PaywallOption(
            product: product,
            price: pricePlaceholder,
            amount: product.period == .year ? 10 : 1,
            monthlyPrice: product.period == .year ? pricePlaceholder : nil,
            trialDays: product.tier == .ultra ? 3 : nil
        )
    }
    
    private let openedTier: PremiumTier
    private let purchases = PurchaseManager.shared
    private let store = StoreManager.shared
    private let paymentStore = PaymentStore.shared
    private let currency = CurrencyManager.shared
    private let language = LanguageManager.shared
    private let haptics = HapticsManager.shared
    private let totals = TotalsCalculator()
    private let minimumRetry = Duration.milliseconds(800)
    
    init(reason: PaywallReason) {
        self.reason = reason
        chosenTier = reason.tier
        openedTier = PurchaseManager.shared.tier
    }
}

// MARK: - Loading
extension PaywallViewModel {
    func load() async {
        await store.loadOptions()
        didLoad = true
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
        
        if liveCatalog.tiers.isEmpty {
            haptics.play(.error)
        }
    }
}

// MARK: - Plans
extension PaywallViewModel {
    func tierTitle(_ tier: PremiumTier) -> String {
        tier == .ultra ? L10n("Paywall.tier.ultra") : L10n("Paywall.tier.premium")
    }
    
    func summary(for tier: PremiumTier) -> String {
        tier == .ultra ? L10n("Paywall.summary.ultra") : L10n("Paywall.summary.premium")
    }
    
    func select(_ product: PremiumProduct) {
        guard !isLoading, selection != product else { return }
        
        chosenPlans[shownTier] = product
        haptics.play(.selection)
    }
    
    private func card(for option: PaywallOption) -> PlanCardContent {
        let title = option.product.period.title
        let price = option.price.unbroken
        let period = periodTitle(option.product.period)
        let badge = catalog.saving(of: option).map { String(format: L10n("Paywall.plan.saving"), percent($0)) }
        let trial = option.trialDays.map { L10n("\($0) Paywall.trialDays") }
        let detail = detail(for: option)
        let spoken: [String?] = isLoading
            ? [tierTitle(option.product.tier), title, L10n("Paywall.buy.loading")]
            : [tierTitle(option.product.tier), title, [price, period].compactMap(\.self).joined(separator: " "), trial, detail, badge]
        
        return PlanCardContent(
            id: option.product,
            title: title,
            badge: badge,
            trial: trial,
            detail: detail,
            price: price,
            period: period,
            accessibilityLabel: spoken.compactMap(\.self).joined(separator: ", ")
        )
    }
    
    private func periodTitle(_ period: PremiumPeriod) -> String? {
        switch period {
        case .year: L10n("Paywall.period.year")
        case .month: L10n("Paywall.period.month")
        case .lifetime: nil
        }
    }
    
    private func detail(for option: PaywallOption) -> String {
        switch option.product.period {
        case .year: option.monthlyPrice.map { String(format: L10n("Paywall.plan.perMonth"), $0.unbroken) } ?? L10n("Paywall.plan.yearly.message")
        case .month: L10n("Paywall.plan.monthly.message")
        case .lifetime: L10n("Paywall.plan.lifetime.message")
        }
    }
    
    private func buyTitle(for option: PaywallOption) -> String {
        let price = option.price.unbroken
        
        if option.trialDays != nil {
            return L10n("Paywall.buy.trial")
        }
        
        switch option.product.period {
        case .lifetime:
            return String(format: L10n("Paywall.buy.lifetime"), price)
        case .year:
            return String(format: upgrades(option) ? L10n("Paywall.buy.upgrade.yearly") : L10n("Paywall.buy.yearly"), price)
        case .month:
            return String(format: upgrades(option) ? L10n("Paywall.buy.upgrade.monthly") : L10n("Paywall.buy.monthly"), price)
        }
    }
    
    private func note(for option: PaywallOption) -> String {
        let price = option.price.unbroken
        
        if option.product.period == .lifetime {
            return L10n("Paywall.note.lifetime")
        }
        if option.trialDays != nil {
            return String(format: option.product.period == .year ? L10n("Paywall.note.trial.yearly") : L10n("Paywall.note.trial.monthly"), price)
        }
        return upgrades(option) ? L10n("Paywall.note.upgrade") : L10n("Paywall.note.subscription")
    }
    
    private func upgrades(_ option: PaywallOption) -> Bool {
        option.product.tier == .ultra && purchases.store.ownsPremiumSubscription
    }
    
    private func percent(_ value: Int) -> String {
        (Double(value) / 100).formatted(.percent.locale(language.locale))
    }
    
    private func unique(_ texts: [String]) -> [String] {
        var seen: Set<String> = []
        return texts.filter { seen.insert($0).inserted }
    }
}

// MARK: - Purchasing
extension PaywallViewModel {
    func buy() async {
        guard canBuy, let product = selection else { return }
        
        isPurchasing = true
        isWaitingForUnlock = true
        defer { isPurchasing = false }
        
        do throws(PurchaseError) {
            switch try await store.purchase(product) {
            case .success: await unlock(product)
            case .pending: wait()
            case .cancelled: break
            }
        } catch {
            fail(message(for: error))
        }
    }
    
    func restore() async {
        guard !isPurchasing else { return }
        
        isPurchasing = true
        isWaitingForUnlock = true
        defer { isPurchasing = false }
        
        do throws(PurchaseError) {
            switch try await store.restore() {
            case .restored where tier > openedTier: finish()
            case .restored: show(L10n("Paywall.restore.current"))
            case .nothing: show(L10n("Paywall.restore.nothing"))
            case .cancelled: break
            }
        } catch {
            fail(error == .otherAccount ? L10n("Paywall.error.otherAccount") : L10n("Paywall.restore.error"))
        }
    }
    
    func tierChanged() {
        if isWaitingForUnlock, tier > openedTier {
            finish()
        }
    }
    
    private func message(for error: PurchaseError) -> String {
        switch error {
        case .network: L10n("Paywall.error.network")
        case .notAllowed: L10n("Paywall.error.notAllowed")
        case .otherAccount: L10n("Paywall.error.otherAccount")
        case .alreadyOwned: L10n("Paywall.error.alreadyOwned")
        case .unavailable: L10n("Paywall.unavailable")
        case .unknown: L10n("Paywall.error")
        }
    }
    
    private func unlock(_ product: PremiumProduct) async {
        if purchases.store.tier < product.tier {
            await store.refresh()
        }
        
        if purchases.store.tier >= product.tier {
            finish()
        } else {
            fail(L10n("Paywall.error.notUnlocked"))
        }
    }
    
    private func wait() {
        isAwaitingApproval = true
        show(L10n("Paywall.pending"))
    }
    
    private func finish() {
        guard !isDone else { return }
        
        haptics.play(.success)
        isDone = true
    }
    
    private func fail(_ message: String) {
        haptics.play(.error)
        show(message)
    }
    
    private func show(_ message: String) {
        alertMessage = message
        isShowingAlert = true
    }
}
