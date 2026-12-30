//
//  PaywallReason.swift
//  Zazuna
//
//  Created by GE-Developer
//

enum PaywallReason: String, Identifiable {
    case general
    case limit
    case assetLimit
    case goalLimit
    case debtLimit
    case locked
    case reminders
    case export
    case widgets
    case compare
    case trends
    case quickSpend
    case appIcon
    case ultra
    case ai
    case imports
    
    var id: String { rawValue }
    
    var tier: PremiumTier {
        self == .ultra || self == .imports ? .ultra : .premium
    }
    
    @MainActor
    var message: String {
        switch self {
        case .general: L10n("Paywall.message.general")
        case .limit: L10n("Paywall.message.limit")
        case .assetLimit: L10n("Paywall.message.assetLimit")
        case .goalLimit: L10n("Paywall.message.goalLimit")
        case .debtLimit: L10n("Paywall.message.debtLimit")
        case .locked: L10n("Paywall.message.locked")
        case .reminders: L10n("Paywall.message.reminders")
        case .export: L10n("Paywall.message.export")
        case .widgets: L10n("Paywall.message.widgets")
        case .compare: L10n("Paywall.message.compare")
        case .trends: L10n("Paywall.message.trends")
        case .quickSpend: L10n("Paywall.message.quickSpend")
        case .appIcon: L10n("Paywall.message.appIcon")
        case .ultra: L10n("Paywall.message.ultra")
        case .ai: L10n("Assistant.paywallMessage")
        case .imports: L10n("Paywall.message.imports")
        }
    }
}
