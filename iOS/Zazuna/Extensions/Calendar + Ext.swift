//
//  Calendar + Ext.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

extension Calendar {
    static var zazuna: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = .current
        calendar.firstWeekday = Calendar.current.firstWeekday
        return calendar
    }
    
    func dayString(from date: Date) -> String {
        let parts = dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }
    
    func date(fromDay day: String) -> Date? {
        let parts = day.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        
        return date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
    }
}
