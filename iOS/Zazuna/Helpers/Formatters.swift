//
//  Formatters.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
struct Formatters {
    static var current: Formatters {
        Formatters(locale: LanguageManager.shared.locale)
    }
    
    var money: MoneyFormatter {
        MoneyFormatter(locale: locale)
    }
    
    var day: DayFormatter {
        DayFormatter(locale: locale)
    }
    
    var dates: SpendDateFormatter {
        SpendDateFormatter(locale: locale)
    }
    
    var incomeDates: IncomeDateFormatter {
        IncomeDateFormatter(locale: locale)
    }
    
    var percent: PercentFormatter {
        PercentFormatter(locale: locale)
    }
    
    let locale: Locale
}
