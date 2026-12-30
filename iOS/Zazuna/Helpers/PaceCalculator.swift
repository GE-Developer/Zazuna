//
//  PaceCalculator.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct PaceCalculator {
    var calendar = Calendar.zazuna
    
    private let monthLimit = 1_200
    private let quotientDigits = 6
    
    func months(left: Decimal, perMonth: Decimal) -> Int? {
        guard left > 0, perMonth > 0 else { return nil }
        
        let quotient = (left / perMonth).rounded(fractionDigits: quotientDigits)
        let whole = quotient.rounded
        let count = whole < quotient ? whole + 1 : whole
        return Int(exactly: NSDecimalNumber(decimal: max(count, 1)))
    }
    
    func month(after count: Int, from today: Date) -> Date? {
        guard count <= monthLimit else { return nil }
        return calendar.date(byAdding: .month, value: count, to: calendar.monthStart(of: today))
    }
    
    func need(left: Decimal, until date: Date, today: Date) -> Decimal? {
        guard left > 0, calendar.startOfDay(for: date) >= calendar.startOfDay(for: today) else { return nil }
        return left / Decimal(calendar.monthCount(until: date, today: today))
    }
}
