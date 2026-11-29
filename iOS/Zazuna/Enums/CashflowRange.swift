//
//  CashflowRange.swift
//  Zazuna
//
//  Created by GE-Developer
//

enum CashflowRange: CaseIterable, Hashable {
    case quarter
    case halfYear
    case year
    case custom
    
    static let presets: [CashflowRange] = [.quarter, .halfYear, .year]
    
    var months: Int? {
        switch self {
        case .quarter: 3
        case .halfYear: 6
        case .year: 12
        case .custom: nil
        }
    }
    
    @MainActor
    var title: String {
        switch self {
        case .quarter: L10n("Trends.range.quarter")
        case .halfYear: L10n("Trends.range.halfYear")
        case .year: L10n("Trends.range.year")
        case .custom: L10n("Trends.range.custom")
        }
    }
}
