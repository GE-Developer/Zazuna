//
//  WriteListFactory.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
struct WriteListFactory {
    private var periods: CardPeriodFormatter {
        CardPeriodFormatter(locale: values.locale, calendar: values.calendar, now: now)
    }
    
    let values: CardValueFormatter
    let now: Date
    let ops: (@MainActor () -> CardOpFactory)?
    
    private let categories = CategoryStore.shared
    private let titles = CommonTitles()
    
    func item(
        rows: [WriteRowItem],
        button: CardButtonItem?,
        isEvery: Bool,
        note: String?,
        query: SearchQuery?,
        lines: [ChangeLineItem] = []
    ) -> WriteListItem {
        let hasChoice = !isEvery && rows.filter { $0.button != nil }.count > 1
        
        return WriteListItem(
            title: hasChoice ? L10n("Assistant.which") : nil,
            lines: lines,
            rows: rows,
            moreTitle: String(format: L10n("Assistant.showAll"), rows.count),
            note: note,
            button: button,
            emptyText: emptyText(for: query),
            search: rows.isEmpty ? query.flatMap { search($0) } : nil
        )
    }
    
    private func emptyText(for query: SearchQuery?) -> String {
        guard let query else { return titles.noResults }
        
        let isDated = query.preset == nil
        let category = query.categoryIDs.first.flatMap { categories.category(id: $0)?.title }
        guard let name = query.words.first ?? category else { return isDated ? L10n("Chat.nothingFound") : titles.noResults }
        guard isDated else { return String(format: L10n("Assistant.empty.word"), name) }
        
        let span = periods.span(of: query, on: now)
        let period = periods.text(from: span.from, to: span.to)
        return String(format: span.from == span.to ? L10n("Assistant.empty.day") : L10n("Assistant.empty.period"), name, period)
    }
    
    private func search(_ query: SearchQuery) -> CardChipItem? {
        guard query.preset == nil else { return nil }
        
        var whole = query
        whole.preset = .allTime
        whole.from = ""
        whole.to = ""
        return ops?().search(whole).map { CardChipItem(id: 0, title: L10n("Assistant.searchAllTime"), op: $0) }
    }
}
