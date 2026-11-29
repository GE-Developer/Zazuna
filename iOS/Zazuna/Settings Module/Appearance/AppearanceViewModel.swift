//
//  AppearanceViewModel.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class AppearanceViewModel {
    var paywall: PaywallReason?
    
    var isBackgroundAnimated: Bool {
        get { motionManager.isBackgroundAnimated }
        set { motionManager.isBackgroundAnimated = newValue }
    }
    
    var backgroundIntensity: Double {
        get { motionManager.backgroundIntensity }
        set {
            guard newValue != motionManager.backgroundIntensity else { return }
            motionManager.backgroundIntensity = newValue
            haptics.selectionChanged()
        }
    }
    
    var patternTitle: String {
        L10n("Appearance.pattern")
    }
    
    var patternValue: String {
        Formatters.current.percent.ratioString(backgroundIntensity)
    }
    
    var title: String {
        L10n("Appearance.title")
    }
    
    var iconTitle: String {
        L10n("Appearance.icon")
    }
    
    var themeTitle: String {
        L10n("Appearance.theme")
    }
    
    var accentTitle: String {
        L10n("Appearance.accent")
    }
    
    var animationTitle: String {
        L10n("Appearance.animation")
    }
    
    
    let icons = AppIcon.allCases
    let themes = AppTheme.allCases
    let accents = AccentColor.allCases
    
    private let themeManager = ThemeManager.shared
    private let accentManager = AccentColorManager.shared
    private let motionManager = MotionManager.shared
    private let haptics = HapticsManager.shared
    private let iconManager = AppIconManager.shared
    private let purchases = PurchaseManager.shared
    
    func animationFooter(isContrast: Bool) -> String {
        let footer = L10n("Appearance.animation.footer")
        return isContrast ? "\(footer) \(L10n("Appearance.pattern.contrast"))" : footer
    }
    
    func isSelected(_ icon: AppIcon) -> Bool {
        iconManager.current == icon
    }
    
    func isLocked(_ icon: AppIcon) -> Bool {
        icon.isPremium && !purchases.isPremium
    }
    
    func isSelected(_ theme: AppTheme) -> Bool {
        themeManager.theme == theme
    }
    
    func isSelected(_ accent: AccentColor) -> Bool {
        accentManager.currentColor == accent
    }
    
    func select(_ icon: AppIcon) {
        guard !iconManager.isChanging else { return }
        guard !isLocked(icon) else {
            paywall = .appIcon
            return
        }
        
        haptics.selectionChanged()
        Task { await iconManager.select(icon) }
    }
    
    func select(_ theme: AppTheme) {
        themeManager.theme = theme
        haptics.selectionChanged()
    }
    
    func select(_ accent: AccentColor) {
        accentManager.currentColor = accent
        haptics.selectionChanged()
    }
}
