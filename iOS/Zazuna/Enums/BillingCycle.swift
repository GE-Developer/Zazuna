//
//  BillingCycle.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

enum BillingCycle: String, Codable, CaseIterable, Identifiable {
    case daily
    case weekly
    case biweekly
    case monthly
    case quarterly
    case semiannual
    case yearly
    
    var id: String { rawValue }
    
    var component: Calendar.Component {
        switch self {
        case .daily, .weekly, .biweekly: .day
        case .monthly, .quarterly, .semiannual: .month
        case .yearly: .year
        }
    }
    
    var step: Int {
        switch self {
        case .daily, .monthly, .yearly: 1
        case .weekly: 7
        case .biweekly: 14
        case .quarterly: 3
        case .semiannual: 6
        }
    }
    
    var occurrencesPerYear: Decimal {
        switch self {
        case .daily: 365
        case .weekly: 52
        case .biweekly: 26
        case .monthly: 12
        case .quarterly: 4
        case .semiannual: 2
        case .yearly: 1
        }
    }
    
    @MainActor
    var title: String {
        switch self {
        case .daily: L10n("BillingCycle.daily")
        case .weekly: L10n("BillingCycle.weekly")
        case .biweekly: L10n("BillingCycle.biweekly")
        case .monthly: L10n("BillingCycle.monthly")
        case .quarterly: L10n("BillingCycle.quarterly")
        case .semiannual: L10n("BillingCycle.semiannual")
        case .yearly: L10n("BillingCycle.yearly")
        }
    }
}
