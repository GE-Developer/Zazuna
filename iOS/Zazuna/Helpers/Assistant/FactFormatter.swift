//
//  FactFormatter.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct FactFormatter: Sendable {
    private var dayStyle: Date.FormatStyle {
        Date.FormatStyle(date: .abbreviated, time: .omitted, locale: locale, calendar: calendar, timeZone: calendar.timeZone)
    }
    
    private var monthStyle: Date.FormatStyle {
        Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone).month(.wide).year()
    }
    
    private var periodStyle: Date.IntervalFormatStyle {
        Date.IntervalFormatStyle(date: .abbreviated, time: .omitted, locale: locale, calendar: calendar, timeZone: calendar.timeZone)
    }
    
    let locale: Locale
    let calendar: Calendar
    
    func string(_ value: FactValue) -> String {
        switch value {
        case .money(let money):
            MoneyFormatter(locale: locale).trimmedStrings(money.amount, code: money.code).full
        case .count(let count):
            count.formatted(.number.locale(locale))
        case .percent(let percent):
            PercentFormatter(locale: locale).percent(Double(percent) / 100)
        case .ratio(let ratio):
            ratio.formatted(.number.precision(.fractionLength(0...2)).locale(locale))
        case .day(let day):
            calendar.date(fromDay: day).map { $0.formatted(dayStyle) } ?? day
        case .period(let from, let to):
            period(from: from, to: to)
        case .month(let month):
            calendar.date(fromDay: month + "-01").map { $0.formatted(monthStyle) } ?? month
        case .text(let text):
            text
        }
    }
    
    private func period(from: String, to: String) -> String {
        guard let start = calendar.date(fromDay: from), let end = calendar.date(fromDay: to) else { return from + " – " + to }
        guard start != end else { return start.formatted(dayStyle) }
        return (min(start, end)..<max(start, end)).formatted(periodStyle)
    }
}
