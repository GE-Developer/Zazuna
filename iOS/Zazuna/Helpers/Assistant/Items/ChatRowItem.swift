//
//  ChatRowItem.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct ChatRowItem: Identifiable, Equatable {
    let id: UUID
    let title: String
    let date: String
    let label: String
    let isUnseen: Bool
    let isSelected: Bool
    
    @MainActor
    init(chat: ChatSummary, isSelected: Bool, today: Date, locale: Locale) {
        let calendar = Calendar.zazuna
        let day = calendar.startOfDay(for: chat.lastActivity)
        let start = calendar.startOfDay(for: today)
        let style = Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone)
        
        id = chat.id
        title = chat.title
        isUnseen = chat.isUnseen
        self.isSelected = isSelected
        let date = if day == start {
            String(format: L10n("Income.when"), L10n("Spends.today"), chat.lastActivity.formatted(style.hour().minute()))
        } else if calendar.date(byAdding: .day, value: 1, to: day) == start {
            L10n("Spends.yesterday")
        } else if calendar.isDate(day, equalTo: start, toGranularity: .year) {
            chat.lastActivity.formatted(style.month(.abbreviated).day())
        } else {
            chat.lastActivity.formatted(style.month(.abbreviated).day().year())
        }
        self.date = date
        label = [chat.title, date, chat.isUnseen ? L10n("Assistant.unread") : nil].compactMap(\.self).joined(separator: ", ")
    }
}
