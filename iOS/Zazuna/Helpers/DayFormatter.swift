//
//  DayFormatter.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct DayFormatter {
    let locale: Locale
    
    func string(_ date: Date) -> String {
        date.formatted(Date.FormatStyle(date: .abbreviated, time: .omitted, locale: locale))
    }
    
    func stringWithTime(_ date: Date) -> String {
        date.formatted(Date.FormatStyle(date: .abbreviated, time: .shortened, locale: locale))
    }
}
