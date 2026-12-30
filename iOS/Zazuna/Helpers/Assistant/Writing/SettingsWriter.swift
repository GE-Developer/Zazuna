//
//  SettingsWriter.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
struct SettingsWriter {
    private let profile = ProfileManager.shared
    private let themes = ThemeManager.shared
    private let accents = AccentColorManager.shared
    private let icons = AppIconManager.shared
    private let motion = MotionManager.shared
    private let haptics = HapticsManager.shared
    private let balance = BalanceSettings.shared
    private let languages = LanguageManager.shared
    private let currency = CurrencyManager.shared
    private let onCode = "on"
    private let percentScale = 100.0
    
    func apply(_ key: SettingKey, value: String) -> Bool {
        switch key {
        case .name:
            profile.rename(value)
        case .theme:
            guard let theme = AppTheme(rawValue: value) else { return false }
            themes.theme = theme
        case .accent:
            guard let accent = AccentColor(rawValue: value) else { return false }
            accents.currentColor = accent
        case .appIcon:
            guard let icon = AppIcon(rawValue: value), icons.canSelect(icon) else { return false }
            Task { [icons, haptics] in
                guard await !icons.select(icon) else { return }
                
                Log.assistant.error("App icon not changed")
                haptics.failure()
            }
        case .backgroundAnimation:
            motion.isBackgroundAnimated = value == onCode
        case .backgroundIntensity:
            guard let percent = Double(value) else { return false }
            motion.backgroundIntensity = percent / percentScale
        case .haptics:
            haptics.isHapticsOn = value == onCode
        case .balance:
            balance.choose(value == onCode)
        case .language:
            guard Language.available(in: .main, current: languages.currentLanguageID).contains(where: { $0.id == value }) else { return false }
            languages.currentLanguageID = value
        case .mainCurrency:
            guard currency.codes.contains(value) else { return false }
            currency.choose(base: value)
        case .entryCurrency:
            guard value == AssistantSettings.mainEntry || currency.codes.contains(value) else { return false }
            currency.choose(entry: value == AssistantSettings.mainEntry ? nil : value)
        }
        
        haptics.play(.selection)
        return true
    }
}
