//
//  MonthBalanceCalculator.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct MonthBalanceCalculator {
    typealias Conversion = TotalsCalculator.Conversion
    
    var calendar = Calendar.zazuna
    
    private var totals: TotalsCalculator {
        TotalsCalculator(calendar: calendar)
    }
    
    private let spends = SpendCalculator()
    
    func billed(of payments: [Payment], inMonthOf date: Date, today: Date, convert: Conversion) -> CostSummary {
        guard
            let month = calendar.dateInterval(of: .month, for: date),
            let interval = billable(month, today: today)
        else { return CostSummary() }
        
        return totals.billed(of: payments, in: interval, convert: convert)
    }
    
    func billable(_ interval: DateInterval, today: Date) -> DateInterval? {
        guard let tomorrow = tomorrow(after: today) else { return nil }
        
        let end = min(interval.end, tomorrow)
        return end > interval.start ? DateInterval(start: interval.start, end: end) : nil
    }
    
    func outgoing(
        payments: [Payment],
        spends monthSpends: [Spend],
        inMonthOf date: Date,
        today: Date,
        baseCode: String,
        convert: Conversion
    ) -> CostSummary {
        billed(of: payments, inMonthOf: date, today: today, convert: convert)
            .adding(spends.summary(of: monthSpends, baseCode: baseCode, convert: convert))
    }
    
    private func tomorrow(after today: Date) -> Date? {
        calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: today))
    }
}
