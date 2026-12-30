//
//  CardPeriodFormatter.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
struct CardPeriodFormatter {
    let locale: Locale
    let calendar: Calendar
    let now: Date
    
    func title(from start: Date, to end: Date, day: Date) -> String {
        let dates = SpendDateFormatter(calendar: calendar, locale: locale)
        if isWhole(.month, from: start, to: end, day: day) { return dates.monthTitle(start, today: now) }
        if isWhole(.year, from: start, to: end, day: day) { return start.formatted(Date.FormatStyle(locale: locale, calendar: calendar).year()) }
        
        let span = [SearchPreset.lastThreeMonths, .allTime].first { self.span(of: $0, on: day) == (start, end) }
        return span.map { title(of: $0) } ?? text(from: start, to: end)
    }
    
    func title(of preset: SearchPreset) -> String {
        switch preset {
        case .thisMonth: L10n("Chat.period.thisMonth")
        case .lastMonth: L10n("Chat.period.lastMonth")
        case .lastThreeMonths: L10n("Chat.period.threeMonths")
        case .thisYear: L10n("Chat.period.thisYear")
        case .allTime: L10n("Chat.period.allTime")
        }
    }
    
    func text(from start: Date, to end: Date) -> String {
        FactFormatter(locale: locale, calendar: calendar).string(.period(from: calendar.dayString(from: start), to: calendar.dayString(from: end)))
    }
    
    func span(of preset: SearchPreset, on day: Date) -> (from: Date, to: Date) {
        span(of: SearchQuery(preset: preset), on: day)
    }
    
    func span(of query: SearchQuery, on day: Date) -> (from: Date, to: Date) {
        let window = SearchEngine(calendar: calendar, today: day).window(of: SearchQuery(from: query.from, to: query.to, preset: query.preset))
        return (window.start, lastDay(of: window))
    }
    
    func dated(_ query: SearchQuery, on day: Date) -> SearchQuery {
        let span = span(of: query, on: day)
        let earliest = self.span(of: .allTime, on: now).from
        return dated(query, from: max(span.from, earliest), to: span.to)
    }
    
    func dated(_ query: SearchQuery, as preset: SearchPreset) -> SearchQuery {
        let span = span(of: preset, on: now)
        var query = dated(query, from: span.from, to: span.to)
        query.compareFrom = ""
        query.compareTo = ""
        return query
    }
    
    func refreshedEnd(from start: Date, to end: Date, day: Date) -> Date {
        let today = calendar.startOfDay(for: now)
        guard end == calendar.startOfDay(for: day) else { return end }
        
        let unit = [Calendar.Component.month, .year].first { isWhole($0, from: start, to: end, day: day) }
        let last = unit.flatMap { calendar.dateInterval(of: $0, for: start) }.map { lastDay(of: $0) }
        return min(last ?? today, today)
    }
    
    private func dated(_ query: SearchQuery, from start: Date, to end: Date) -> SearchQuery {
        var query = query
        query.preset = nil
        query.from = calendar.dayString(from: start)
        query.to = calendar.dayString(from: end)
        return query
    }
    
    private func isWhole(_ unit: Calendar.Component, from start: Date, to end: Date, day: Date) -> Bool {
        guard start != end, let interval = calendar.dateInterval(of: unit, for: start), interval.start == start, end < interval.end else { return false }
        return end == lastDay(of: interval) || end == calendar.startOfDay(for: day)
    }
    
    private func lastDay(of interval: DateInterval) -> Date {
        calendar.date(byAdding: .day, value: -1, to: interval.end) ?? interval.start
    }
}
