//
//  Calendar + Ext.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation
import os

extension Calendar {
    static var zazuna: Calendar {
        let timeZone = TimeZone.current
        let locale = Locale.current
        let firstWeekday = Calendar.current.firstWeekday
        
        return zazunaCache.withLock { cache in
            if let stored = cache, stored.timeZone == timeZone, stored.locale == locale, stored.firstWeekday == firstWeekday {
                return stored.calendar
            }
            
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = timeZone
            calendar.locale = locale
            calendar.firstWeekday = firstWeekday
            cache = (timeZone: timeZone, locale: locale, firstWeekday: firstWeekday, calendar: calendar)
            return calendar
        }
    }
    
    private static let zazunaCache = OSAllocatedUnfairLock<(timeZone: TimeZone, locale: Locale, firstWeekday: Int, calendar: Calendar)?>(initialState: nil)
    
    func dayString(from date: Date) -> String {
        let parts = dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }
    
    func monthString(from date: Date) -> String {
        let parts = dateComponents([.year, .month], from: date)
        return String(format: "%04d-%02d", parts.year ?? 0, parts.month ?? 0)
    }
    
    func date(fromDay day: String) -> Date? {
        let parts = day.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        
        return date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
    }
    
    func monthStart(of date: Date) -> Date {
        dateInterval(of: .month, for: date)?.start ?? date
    }
    
    func monthNumber(of date: Date) -> Int {
        let parts = dateComponents([.year, .month], from: date)
        return (parts.year ?? 0) * 12 + (parts.month ?? 1) - 1
    }
    
    func monthCount(until date: Date, today: Date) -> Int {
        max(monthNumber(of: date) - monthNumber(of: today), 1)
    }
}
