//
//  TrendsPreset.swift
//  Zazuna
//
//  Created by GE-Developer
//

enum TrendsPreset: CaseIterable, Identifiable {
    case yearToDate
    case lastYear
    
    var id: Self { self }
    
    @MainActor
    var title: String {
        switch self {
        case .yearToDate: L10n("Trends.range.yearToDate")
        case .lastYear: L10n("Trends.range.lastYear")
        }
    }
    
    func span(current: Int) -> MonthSpan {
        let january = current - current % 12
        
        switch self {
        case .yearToDate: return MonthSpan(first: january, last: current)
        case .lastYear: return MonthSpan(first: january - 12, last: january - 1)
        }
    }
}
