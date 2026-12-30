//
//  CardAgeFormatter.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
struct CardAgeFormatter {
    let locale: Locale
    let calendar: Calendar
    let now: Date
    
    func text(for day: String) -> String? {
        guard !day.isEmpty, day != calendar.dayString(from: now) else { return nil }
        return String(format: L10n("Assistant.asOf"), FactFormatter(locale: locale, calendar: calendar).string(.day(day)))
    }
    
    func refresh(day: String, op: AssistantOp?) -> CardRefreshItem? {
        guard let op, let text = text(for: day) else { return nil }
        return CardRefreshItem(text: text, title: L10n("Assistant.refresh"), op: op)
    }
}
