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
    
    private var monthsWithSpends: Set<Int> {
        Set(store.months.map { calendar.monthNumber(of: $0) })
    }
    
    private let store = SpendStore.shared
    private let totals = MonthTotals()
    
    func months(today: Date) -> [Date] {
        let current = calendar.monthStart(of: today)
        let stored = store.months
        let following = stored.compactMap { calendar.date(byAdding: .month, value: 1, to: $0) }
        let withSpends = monthsWithSpends
        
        return Set([current] + stored + following)
            .filter { $0 <= current && hasData(before: $0, today: today, withSpends: withSpends) }
            .sorted(by: >)
    }
    
    func hasData(before month: Date, today: Date) -> Bool {
        hasData(before: month, today: today, withSpends: monthsWithSpends)
    }
    
    private func hasData(before month: Date, today: Date, withSpends: Set<Int>) -> Bool {
        guard let previous = calendar.date(byAdding: .month, value: -1, to: month) else { return false }
        return withSpends.contains(calendar.monthNumber(of: previous)) || totals.regular(inMonthOf: previous, today: today).amount > 0
    }
}
