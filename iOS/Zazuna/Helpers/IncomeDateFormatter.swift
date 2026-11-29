//
//  IncomeDateFormatter.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
struct IncomeDateFormatter {
    var calendar = Calendar.zazuna
    
    let locale: Locale
    
    func whenText(_ date: Date, today: Date) -> String {
        String(format: L10n("Income.when"), RelativeDay(from: today, to: date, calendar: calendar).title, dayText(date))
    }
    
    func dayText(_ date: Date) -> String {
        date.formatted(Date.FormatStyle(locale: locale, calendar: calendar).day().month(.wide))
            .replacingOccurrences(of: " ", with: "\u{00A0}")
    }
    
    func dayText(_ date: Date, today: Date) -> String {
        guard !calendar.isDate(date, equalTo: today, toGranularity: .year) else { return dayText(date) }
        
        return date.formatted(Date.FormatStyle(locale: locale, calendar: calendar).day().month(.wide).year())
            .replacingOccurrences(of: " ", with: "\u{00A0}")
    }
}
