//
//  SettingsViewModel.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class SettingsViewModel {
    var paywall: PaywallReason?
    var balanceForm: BalanceDraft?
    var isDeveloperShown = false
    var page: SettingsPage?
    
    var isHapticsOn: Bool {
        didSet { haptics.isHapticsOn = isHapticsOn }
    }
    
    var currencyCode: String {
        get { currency.baseCode }
        set { currency.choose(base: newValue) }
    }
    
    var entryChoice: String? {
        get { currency.entryChoice }
        set { currency.choose(entry: newValue) }
    }
    
    var isBalanceOn: Bool {
        get { balance.isOn }
        set {
            balance.choose(newValue)
            guard newValue else { return }
            balanceForm = balanceService.newDraft()
        }
    }
    
    var isPremium: Bool {
        purchases.isPremium
    }
    
    var isUltra: Bool {
        purchases.isUltra
    }
    
    var canManageSubscription: Bool {
        purchases.testTier == nil && purchases.store.hasOwnSubscription
    }
    
    var canUpgrade: Bool {
        purchases.tier == .premium && purchases.canPurchase && (store.options.isEmpty || store.options.contains { $0.product.tier == .ultra })
    }
    
    var premiumTitle: String {
        isUltra ? L10n("Paywall.title.ultra") : L10n("Paywall.title")
    }
    
    var premiumText: String {
        guard purchases.testTier == nil else { return L10n("Settings.premium.test") }
        
        return switch purchases.state {
        case .lifetime: PremiumPeriod.lifetime.title
        case .renewing(.year): PremiumPeriod.year.title
        case .renewing: PremiumPeriod.month.title
        case .trial(let end): String(format: L10n("Settings.premium.trial"), day(end))
        case .ending(let end): String(format: L10n("Settings.premium.until"), day(end))
        case .familyShared: L10n("Settings.premium.family")
        case .paymentIssue: L10n("Settings.premium.paymentIssue")
        case .gift(let end): end.map { String(format: L10n("Settings.premium.until"), day($0)) } ?? L10n("Settings.premium.gift")
        case nil: ""
        }
    }
    
    var premiumFooter: String? {
        let notes = [storeNote, grants.grant?.message].compactMap(\.self)
        return notes.isEmpty ? nil : notes.joined(separator: "\n\n")
    }
    
    var hasHaptics: Bool {
        haptics.isSupported
    }
    
    var isImportShown: Bool {
        ai.importAvailability != .hidden || hasImportHistory
    }
    
    var entryText: String {
        currency.isEntryFollowingBase ? L10n("Settings.entryCurrency.same") : currency.entryCode
    }
    
    var entryTitle: String {
        L10n("Settings.entryCurrency")
    }
    
    var entryFollow: CurrencyFollow {
        let base = CurrencyFactory(locale: language.locale).currency(for: currency.baseCode)
        return CurrencyFollow(
            title: L10n("Settings.entryCurrency.same"),
            subtitle: "\(base.name) (\(base.code))",
            screenTitle: entryTitle,
            footer: L10n("Settings.entryCurrency.footer")
        )
    }
    
    var balanceTitle: String {
        L10n("Balance.title")
    }
    
    var languageText: String {
        Language.nativeName(of: language.currentLanguageID)
    }
    
    var accountHint: String {
        L10n("Settings.account.hint")
    }
    
    var accountText: String {
        auth.email ?? ""
    }
    
    var preferencesTitle: String {
        L10n("Settings.Section.customize")
    }
    
    var currencyTitle: String {
        L10n("Settings.currency")
    }
    
    var aboutTitle: String {
        L10n("About.title")
    }
    
    var sourcesTitle: String {
        L10n("DataSources.title")
    }
    
    var rateTitle: String {
        L10n("About.rate")
    }
    
    var shareTitle: String {
        L10n("About.share")
    }
    
    var privacyTitle: String {
        L10n("About.privacy")
    }
    
    var termsTitle: String {
        L10n("Paywall.terms")
    }
    
    var projectTitle: String {
        L10n("About.project")
    }
    
    var versionText: String {
        String(format: L10n("Settings.version"), version)
    }
    
    var appearanceTitle: String {
        L10n("Appearance.title")
    }
    
    var languageTitle: String {
        L10n("Language.title")
    }
    
    var hapticsTitle: String {
        L10n("Settings.haptics")
    }
    
    var exportTitle: String {
        L10n("Export.title")
    }
    
    var exportFormat: String {
        L10n("Export.format")
    }
    
    var importTitle: String {
        L10n("Settings.import")
    }
    
    var customizationTitle: String {
        L10n("Settings.Section.personalize")
    }
    
    var dataTitle: String {
        L10n("Settings.Section.data")
    }
    
    var premiumMessage: String {
        L10n("Settings.premium.message")
    }
    
    var manageSubscriptionTitle: String {
        L10n("Settings.premium.manage")
    }
    
    var upgradeTitle: String {
        L10n("Settings.premium.upgrade")
    }
    
    private(set) var isVersionArmed = false
    private(set) var scrollsToData = false
    
    private var disarm: Task<Void, Never>?
    
    private var storeNote: String? {
        let status = purchases.store
        guard purchases.testTier == nil else { return nil }
        
        if status.hasDoublePremium { return L10n("Settings.premium.double") }
        if status.hasFamilyDouble { return L10n("Settings.premium.familyDouble") }
        if status.keepsLifetimeAfterUltra { return L10n("Settings.premium.keepsLifetime") }
        return nil
    }
    
    private var hasImportHistory: Bool {
        !importHistory.records.isEmpty
    }
    
    let titles = CommonTitles()
    let subscriptionsURL = AppLink.subscriptions.url
    let appStoreURL = AppLink.appStore.url
    
    private let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""
    private let purchases = PurchaseManager.shared
    private let store = StoreManager.shared
    private let grants = GrantManager.shared
    private let auth = AuthManager.shared
    private let currency = CurrencyManager.shared
    private let balance = BalanceSettings.shared
    private let balanceService = BalanceService.shared
    private let language = LanguageManager.shared
    private let haptics = HapticsManager.shared
    private let profile = ProfileManager.shared
    private let ai = AIManager.shared
    private let importHistory = ImportHistoryStore.shared
    private let router = AppRouter.shared
    
    init() {
        isHapticsOn = haptics.isHapticsOn
        
        let requested = router.takeSettingsPage()
        scrollsToData = requested == .data
        page = scrollsToData ? nil : requested
    }
    
    // MARK: - Premium
    
    func manageSubscription() async -> Bool {
        guard await store.showManageSubscriptions() else { return false }
        await store.refresh()
        return true
    }
    
    func loadOptions() async {
        guard purchases.tier == .premium else { return }
        await store.loadOptions()
    }
    
    // MARK: - Greeting
    
    func greeting(at date: Date) -> String {
        DayPeriod.greeting(at: date, name: profile.name)
    }
    
    func shortGreeting(at date: Date) -> String {
        DayPeriod(date: date).greeting
    }
    
    // MARK: - Developer access
    
    func armVersion() {
        guard grants.grant?.isDeveloper == true else { return }
        isVersionArmed.toggle()
        haptics.play(.success)
        disarm?.cancel()
        guard isVersionArmed else { return }
        
        disarm = Task {
            try? await Task.sleep(for: .seconds(40))
            guard !Task.isCancelled else { return }
            disarmVersion()
            haptics.play(.selection)
        }
    }
    
    func disarmVersion() {
        disarm?.cancel()
        isVersionArmed = false
    }
    
    func openDeveloper() {
        guard isVersionArmed else { return }
        haptics.play(.heavy)
        disarmVersion()
        isDeveloperShown = true
    }
    
    // MARK: - Pages
    
    func dataRevealed() {
        scrollsToData = false
    }
    
    // MARK: - Formatting
    
    private func day(_ date: Date) -> String {
        Formatters.current.day.string(date)
    }
}
