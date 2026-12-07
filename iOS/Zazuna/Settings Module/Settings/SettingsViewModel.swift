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
    var isDeveloperShown = false
    
    var isPremium: Bool {
        purchases.isPremium
    }
    
    var hasSubscription: Bool {
        purchases.owned.contains(.monthly)
    }
    
    var hasDoublePremium: Bool {
        purchases.owned.contains(.lifetime) && purchases.isSubscriptionRenewing
    }
    
    var doublePremiumText: String {
        L10n("Settings.premium.double")
    }
    
    var premiumText: String {
        if purchases.owned.contains(.lifetime) { return L10n("Settings.premium.lifetime") }
        guard hasSubscription else { return "" }
        
        guard let end = purchases.premiumUntil, !purchases.isSubscriptionRenewing else { return L10n("Settings.premium.monthly") }
        return String(format: L10n("Settings.premium.until"), Formatters.current.day.string(end))
    }
    
    var hasHaptics: Bool {
        haptics.isSupported
    }
    
    var isHapticsOn: Bool {
        didSet { haptics.isHapticsOn = isHapticsOn }
    }
    
    var currencyCode: String {
        get { currency.baseCode }
        set {
            currency.baseCode = newValue
            SyncManager.shared.settingsChanged([SyncSettingsField.baseCurrency])
        }
    }
    
    var entryChoice: String? {
        get { currency.entryChoice }
        set {
            currency.entryChoice = newValue
            SyncManager.shared.settingsChanged([SyncSettingsField.entryCurrency])
        }
    }
    
    var entryText: String {
        currency.isEntryFollowingBase ? L10n("Settings.entryCurrency.same") : currency.entryCode
    }
    
    var entryTitle: String {
        L10n("Settings.entryCurrency")
    }
    
    var entryFollow: CurrencyFollow {
        let base = CurrencyFactory(locale: language.locale).currency(for: currency.baseCode)
        return CurrencyFollow(title: L10n("Settings.entryCurrency.same"), subtitle: "\(base.name) (\(base.code))", screenTitle: entryTitle)
    }
    
    var currencyFooter: String {
        L10n("Settings.entryCurrency.footer")
    }
    
    var languageText: String {
        Language.nativeName(of: language.currentLanguageID)
    }
    
    var accountTitle: String {
        L10n("Account.title")
    }
    
    var accountText: String {
        auth.email ?? ""
    }
    
    var title: String {
        L10n("Settings.title")
    }
    
    var closeTitle: String {
        L10n("Settings.close")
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
    
    var premiumTitle: String {
        L10n("Paywall.title")
    }
    
    var premiumMessage: String {
        L10n("Settings.premium.message")
    }
    
    var manageSubscriptionTitle: String {
        L10n("Settings.premium.manage")
    }
    
    private(set) var isVersionArmed = false
    
    private var disarm: Task<Void, Never>?
    
    let subscriptionsURL = AppLink.subscriptions.url
    let appStoreURL = AppLink.appStore.url
    
    private let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""
    private let purchases = PurchaseManager.shared
    private let auth = AuthManager.shared
    private let currency = CurrencyManager.shared
    private let language = LanguageManager.shared
    private let haptics = HapticsManager.shared
    private let profile = ProfileManager.shared
    
    init() {
        isHapticsOn = haptics.isHapticsOn
    }
    
    func refreshPurchases() async {
        await purchases.refreshOwned()
    }
    
    func greeting(at date: Date) -> String {
        let period = DayPeriod(date: date)
        guard let name = profile.name, !name.isEmpty else { return period.greeting }
        return period.greeting(name: name)
    }
    
    func shortGreeting(at date: Date) -> String {
        DayPeriod(date: date).greeting
    }
    
    func armVersion() {
        isVersionArmed.toggle()
        haptics.notification(type: .success)
        disarm?.cancel()
        guard isVersionArmed else { return }
        
        disarm = Task {
            try? await Task.sleep(for: .seconds(40))
            guard !Task.isCancelled else { return }
            disarmVersion()
            haptics.selectionChanged()
        }
    }
    
    func disarmVersion() {
        disarm?.cancel()
        isVersionArmed = false
    }
    
    func openDeveloper() {
        guard isVersionArmed else { return }
        haptics.impact(style: .heavy)
        disarmVersion()
        isDeveloperShown = true
    }
}
