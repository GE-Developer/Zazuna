//
//  SpendDateFormatter.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
struct SpendDateFormatter {
    var calendar = Calendar.zazuna
    
    let locale: Locale
    
    func dayTitle(_ day: Date, today: Date) -> String {
        if calendar.isDate(day, inSameDayAs: today) { return L10n("Spends.today") }
        
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: today), calendar.isDate(day, inSameDayAs: yesterday) {
            return L10n("Spends.yesterday")
        }
        
        let style = Date.FormatStyle(locale: locale, calendar: calendar)
            .weekday(.abbreviated)
            .day()
            .month(.abbreviated)
        
        return day.formatted(isThisYear(day, today: today) ? style : style.year())
    }
    
    func monthName(_ month: Date, today: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.calendar = calendar
        formatter.dateFormat = isThisYear(month, today: today) ? "LLLL" : "LLLL y"
        return formatter.string(from: month)
    }
    
    func monthTitle(_ month: Date, today: Date) -> String {
        let name = monthName(month, today: today)
        return name.capitalizedFirst(with: locale)
    }
    
    private func isThisYear(_ date: Date, today: Date) -> Bool {
        calendar.isDate(date, equalTo: today, toGranularity: .year)
    }
}
