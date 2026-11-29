//
//  CalendarWidgetViewModel.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
struct CalendarWidgetViewModel {
    var monthTitle: String {
        schedule.today
            .formatted(dateStyle.month(.wide))
            .capitalized(with: locale)
    }
    
    var monthShortTitle: String {
        schedule.today
            .formatted(dateStyle.month(.abbreviated))
            .capitalized(with: locale)
    }
    
    var weekTitle: String {
        L10n("Widget.week")
    }
    
    var weekShortTitle: String {
        L10n("Widget.week.short")
    }
    
    var monthAmount: MoneyStrings {
        factory.money(monthCost.amount, code: schedule.baseCode)
    }
    
    var monthNote: String {
        monthCost.excludedText ?? CostMode.stillToPay.title
    }
    
    var monthShortNote: String {
        shortNote(of: monthCost) ?? CostMode.stillToPay.title
    }
    
    var weekAmount: MoneyStrings {
        factory.money(weekCost.amount, code: schedule.baseCode)
    }
    
    var weekNote: String? {
        weekCost.excludedText
    }
    
    var weekShortNote: String? {
        shortNote(of: weekCost)
    }
    
    var weekdays: [String] {
        let symbols = localizedCalendar.shortStandaloneWeekdaySymbols
        let first = schedule.calendar.firstWeekday - 1
        return Array(symbols[first...] + symbols[..<first])
    }
    
    private var monthCost: CostSummary {
        schedule.monthProgress.left
    }
    
    private var weekCost: CostSummary {
        schedule.sum(of: week.flatMap(\.dues))
    }
    
    private var locale: Locale { LanguageManager.shared.locale }
    
    private var localizedCalendar: Calendar {
        var calendar = schedule.calendar
        calendar.locale = locale
        return calendar
    }
    
    private var dateStyle: Date.FormatStyle {
        Date.FormatStyle(locale: locale, calendar: schedule.calendar)
    }
    
    let week: [CalendarDay]
    let weeks: [[CalendarDay?]]
    let paymentsURL = DeepLink.payments.url
    
    private let schedule: WidgetSchedule
    private let factory: DueItemFactory
    
    init(schedule: WidgetSchedule) {
        self.schedule = schedule
        factory = DueItemFactory(schedule: schedule)
        week = schedule.week
        weeks = schedule.weeks
    }
    
    func weekday(of day: CalendarDay) -> String {
        day.date.formatted(dateStyle.weekday(.abbreviated))
    }
    
    private func shortNote(of cost: CostSummary) -> String? {
        cost.excludedCount > 0 ? String(format: L10n("Widget.noRate"), cost.excludedCount) : nil
    }
}
