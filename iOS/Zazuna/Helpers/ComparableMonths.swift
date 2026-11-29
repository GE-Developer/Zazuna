//
//  ComparableMonths.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
struct ComparableMonths {
    private var calendar: Calendar {
        .zazuna
    }
    
    private let store = SpendStore.shared
    private let totals = MonthTotals()
    
    func months(today: Date) -> [Date] {
        guard let current = calendar.dateInterval(of: .month, for: today)?.start else { return [] }
        
        let stored = store.months
        let following = stored.compactMap { calendar.date(byAdding: .month, value: 1, to: $0) }
        
        return Set([current] + stored + following)
            .filter { $0 <= current && hasData(before: $0, today: today) }
            .sorted(by: >)
    }
    
    func hasData(before month: Date, today: Date) -> Bool {
        guard let previous = calendar.date(byAdding: .month, value: -1, to: month) else { return false }
        return !store.spends(inMonthOf: previous).isEmpty || totals.regular(inMonthOf: previous, today: today).amount > 0
    }
}
