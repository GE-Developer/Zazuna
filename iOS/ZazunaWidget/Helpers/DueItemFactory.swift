//
//  DueItemFactory.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
struct DueItemFactory {
    private var locale: Locale { LanguageManager.shared.locale }
    
    private var dateStyle: Date.FormatStyle {
        Date.FormatStyle(locale: locale, calendar: schedule.calendar)
    }
    
    let schedule: WidgetSchedule
    
    func item(for due: PaymentDue) -> DueItem? {
        guard let date = schedule.calendar.date(fromDay: due.day) else { return nil }
        
        let period = DuePeriod(from: schedule.today, to: date, calendar: schedule.calendar)
        
        return DueItem(
            due: due,
            amount: money(due.amount, code: due.currencyCode),
            dueText: period.shortTitle,
            dueShortText: period.compactTitle,
            dayNumber: date.formatted(dateStyle.day()),
            monthName: date.formatted(dateStyle.month(.abbreviated)),
            shortDate: date.formatted(dateStyle.day().month(.abbreviated)),
            moreCount: schedule.dues(on: date).count - 1
        )
    }
    
    func money(_ amount: Decimal?, code: String) -> MoneyStrings {
        MoneyFormatter(locale: locale).strings(amount, code: code)
    }
}
