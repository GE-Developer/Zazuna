//
//  SettingRowFactory.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
struct SettingRowFactory {
    private let currency = CurrencyManager.shared
    private let balance = BalanceSettings.shared
    private let profile = ProfileManager.shared
    private let themes = ThemeManager.shared
    private let accents = AccentColorManager.shared
    private let motion = MotionManager.shared
    private let haptics = HapticsManager.shared
    private let languages = LanguageManager.shared
    
    func items() -> [CardRowItem] {
        let contents: [CardRowContent?] = [
            .value(title: title(of: .mainCurrency), value: currency.baseCode),
            .value(title: title(of: .entryCurrency), value: currency.isEntryFollowingBase ? L10n("Settings.entryCurrency.same") : currency.entryCode),
            .value(title: title(of: .balance), value: switchText(balance.isOn)),
            profile.name.map { .value(title: title(of: .name), value: $0) },
            .value(title: title(of: .theme), value: themes.theme.title),
            .value(title: title(of: .accent), value: accents.currentColor.title),
            .value(title: title(of: .backgroundAnimation), value: switchText(motion.isBackgroundAnimated)),
            .value(title: title(of: .haptics), value: switchText(haptics.isHapticsOn)),
            .value(title: title(of: .language), value: Language.nativeName(of: languages.currentLanguageID))
        ]
        return contents.compactMap(\.self).enumerated().map { CardRowItem(id: $0.offset, ref: nil, name: "", content: $0.element) }
    }
    
    func title(of key: SettingKey) -> String {
        switch key {
        case .name: L10n("PaymentForm.name")
        case .theme: L10n("Appearance.theme")
        case .accent: L10n("Appearance.accent")
        case .appIcon: L10n("Appearance.icon")
        case .backgroundAnimation: L10n("Appearance.animation")
        case .backgroundIntensity: L10n("Appearance.pattern")
        case .haptics: L10n("Settings.haptics")
        case .balance: L10n("Balance.title")
        case .language: L10n("Language.title")
        case .mainCurrency: L10n("Settings.currency")
        case .entryCurrency: L10n("Settings.entryCurrency")
        }
    }
    
    func switchText(_ isOn: Bool) -> String {
        isOn ? L10n("Assistant.on") : L10n("Assistant.off")
    }
}
