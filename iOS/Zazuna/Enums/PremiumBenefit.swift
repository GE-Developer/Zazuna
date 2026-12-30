//
//  PremiumBenefit.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

enum PremiumBenefit: String, CaseIterable, Identifiable {
    case payments
    case reminders
    case trends
    case compare
    case widgets
    case export
    case appIcon
    case scans
    
    var id: String { rawValue }
    
    @MainActor
    var title: String {
        switch self {
        case .payments: L10n("Paywall.benefit.payments")
        case .reminders: L10n("Paywall.benefit.reminders")
        case .trends: L10n("Paywall.benefit.trends")
        case .compare: L10n("Paywall.benefit.compare")
        case .widgets: L10n("Paywall.benefit.widgets")
        case .export: L10n("Paywall.benefit.export")
        case .appIcon: L10n("Paywall.benefit.appIcon")
        case .scans: L10n("Assistant.benefit")
        }
    }
    
    @MainActor
    var message: String {
        switch self {
        case .payments: L10n("Paywall.benefit.payments.message")
        case .reminders: L10n("Paywall.benefit.reminders.message")
        case .trends: L10n("Paywall.benefit.trends.message")
        case .compare: L10n("Paywall.benefit.compare.message")
        case .widgets: L10n("Paywall.benefit.widgets.message")
        case .export: L10n("Paywall.benefit.export.message")
        case .appIcon: L10n("Paywall.benefit.appIcon.message")
        case .scans: L10n("Assistant.benefit.message")
        }
    }
}
