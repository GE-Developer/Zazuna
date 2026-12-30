//
//  CostPeriod.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

enum CostPeriod: String, Codable, CaseIterable, Identifiable {
    case day
    case week
    case month
    case year
    
    var id: String { rawValue }
    
    var component: Calendar.Component {
        switch self {
        case .day: .day
        case .week: .weekOfYear
        case .month: .month
        case .year: .year
        }
    }
    
    var countPerYear: Decimal {
        switch self {
        case .day: 365
        case .week: 52
        case .month: 12
        case .year: 1
        }
    }
    
    var modes: [CostMode] {
        self == .day ? [.timeAdjusted, .stillToPay] : CostMode.allCases
    }
    
    @MainActor
    var title: String {
        switch self {
        case .day: L10n("CostPeriod.day")
        case .week: L10n("CostPeriod.week")
        case .month: L10n("CostPeriod.month")
        case .year: L10n("CostPeriod.year")
        }
    }
}
