//
//  CashflowFormatter.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
struct CashflowFormatter {
    var calendar = Calendar.zazuna
    
    private var money: MoneyFormatter {
        MoneyFormatter(locale: locale)
    }
    
    private var dates: SpendDateFormatter {
        SpendDateFormatter(calendar: calendar, locale: locale)
    }
    
    let locale: Locale
    
    func period(from first: Date, to last: Date) -> String {
        let end = unbroken(month(last, format: "LLLL y"))
        guard !calendar.isDate(first, equalTo: last, toGranularity: .month) else { return capitalized(end) }
        
        let isSameYear = calendar.isDate(first, equalTo: last, toGranularity: .year)
        return capitalized("\(unbroken(month(first, format: isSameYear ? "LLLL" : "LLLL y"))) – \(end)")
    }
    
    func shortPeriod(from first: Date, to last: Date) -> String {
        let end = shortMonth(last)
        guard !calendar.isDate(first, equalTo: last, toGranularity: .month) else { return capitalized(end) }
        return capitalized("\(shortMonth(first)) – \(end)")
    }
    
    func lockedPeriod(from first: Date, to last: Date, count: Int) -> String {
        guard calendar.isDate(first, equalTo: last, toGranularity: .year), count < 12 else {
            return capitalized("\(month(first, format: "LLL y")) – \(month(last, format: "LLL y"))")
        }
        
        return shortPeriod(from: first, to: last)
    }
    
    func monthYear(_ date: Date) -> String {
        capitalized(month(date, format: "LLLL y"))
    }
    
    func shortMonth(_ date: Date) -> String {
        month(date, format: "LLL")
    }
    
    func monthTitle(_ date: Date, today: Date) -> String {
        dates.monthTitle(date, today: today)
    }
    
    func axis(_ value: Double) -> String {
        value.formatted(.number.notation(.compactName).precision(.fractionLength(0...1)).locale(locale))
    }
    
    func signed(_ amount: Decimal, code: String) -> MoneyStrings {
        money.signedStrings(amount.rounded, code: code)
    }
    
    func plain(_ amount: Decimal, code: String) -> MoneyStrings {
        money.roundedStrings(amount.rounded, code: code)
    }
    
    func percent(_ part: Decimal, of total: Decimal) -> String {
        let formatter = PercentFormatter(locale: locale)
        let ratio = total > 0 ? (part / total).double : 0
        return ratio > 0 && ratio < 0.005 ? "<\(formatter.percent(0.01))" : formatter.percent(ratio)
    }
    
    private func month(_ date: Date, format: String) -> String {
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.calendar = calendar
        formatter.dateFormat = format
        return formatter.string(from: date)
    }
    
    private func capitalized(_ text: String) -> String {
        text.capitalizedFirst(with: locale)
    }
    
    private func unbroken(_ text: String) -> String {
        text.replacingOccurrences(of: " ", with: "\u{00A0}")
    }
}
