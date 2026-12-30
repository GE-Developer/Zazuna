//
//  SuggestionFactory.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
struct SuggestionFactory {
    private var periods: CardPeriodFormatter {
        CardPeriodFormatter(locale: locale, calendar: calendar, now: today)
    }
    
    let locale: Locale
    let calendar: Calendar
    let today: Date
    let ops: @MainActor () -> CardOpFactory
    
    private let categories = CategoryStore.shared
    
    func starters(for specs: [StarterSpec]) -> [StarterItem] {
        specs.enumerated().map { StarterItem(id: $0.offset, spec: $0.element, title: title(of: $0.element)) }
    }
    
    func op(for spec: StarterSpec) -> AssistantOp? {
        switch spec {
        case .context(let entry):
            let category = entry.categoryID.flatMap { categories.category(id: $0) }
            let kinds = category.map { [$0.kind] } ?? (entry.side == .income ? [.income] : [])
            return monthOp(entry.month ?? today, kinds: kinds, categoryID: category?.id)
        case .categoryThisMonth(let id):
            return categories.category(id: id).flatMap { monthOp(today, kinds: [$0.kind], categoryID: id) }
        case .due:
            return AssistantOp(kind: .show, type: ShowType.upcoming.rawValue)
        case .debts:
            return AssistantOp(kind: .show, type: ShowType.debts.rawValue)
        case .goals:
            return AssistantOp(kind: .show, type: ShowType.goals.rawValue)
        case .review, .assets, .example:
            return nil
        }
    }
    
    func followUps(in messages: [AssistantMessage]) -> [FollowUpItem] {
        guard let latest = latestCard(in: messages) else { return [] }
        
        return AssistantFollowUps.specs(for: latest.card, next: latest.next).enumerated().compactMap { index, spec in
            let op = op(for: spec, of: latest.card)
            guard spec.posts || op != nil else { return nil }
            return FollowUpItem(id: index, title: title(of: spec), op: op)
        }
    }
    
    private func latestCard(in messages: [AssistantMessage]) -> (card: AssistantPayload, next: AssistantPayload?)? {
        let start = (messages.lastIndex { $0.payload.isQuestion } ?? -1) + 1
        guard let index = messages[start...].lastIndex(where: { $0.payload.isCard }) else { return nil }
        return (messages[index].payload, messages.dropFirst(index + 1).first?.payload)
    }
    
    // MARK: - Operations
    
    private func op(for spec: FollowUpSpec, of card: AssistantPayload) -> AssistantOp? {
        guard case .search(let card) = card else { return nil }
        
        var query = periods.dated(card.query, on: calendar.date(fromDay: card.day) ?? today)
        
        switch spec {
        case .group(let grouping):
            query.group = grouping
            query.sort = nil
            query.limit = 0
            query.skip = 0
        case .preset(let preset):
            query = periods.dated(query, as: preset)
        case .previous:
            let shown = periods.span(of: query, on: today)
            guard
                shown.from > periods.span(of: .allTime, on: today).from,
                let previous = SearchEngine(calendar: calendar, today: today).previousSpan(start: shown.from, stop: shown.to)
            else { return nil }
            query.from = calendar.dayString(from: previous.from)
            query.to = calendar.dayString(from: previous.to)
        case .why, .explain, .review:
            return nil
        }
        
        return ops().search(query)
    }
    
    private func monthOp(_ month: Date, kinds: [CategoryKind], categoryID: UUID?) -> AssistantOp? {
        let start = calendar.monthStart(of: month)
        let end = calendar.date(byAdding: DateComponents(month: 1, day: -1), to: start) ?? start
        
        return ops().search(SearchQuery(
            kinds: kinds,
            categoryIDs: [categoryID].compactMap(\.self),
            from: calendar.dayString(from: start),
            to: calendar.dayString(from: min(end, today)),
            group: categoryID == nil ? .category : .none
        ))
    }
    
    // MARK: - Titles
    
    private func title(of spec: StarterSpec) -> String {
        switch spec {
        case .context(let entry):
            let subject = entry.categoryID.map { categoryName($0) } ?? entry.side.title
            let month = entry.month.map { monthTitle(calendar.monthString(from: $0)) }
            return String(format: L10n("Assistant.starter.category"), subject, month ?? periods.title(of: .thisMonth))
        case .review(let month):
            return reviewTitle(month)
        case .categoryThisMonth(let id):
            return String(format: L10n("Assistant.starter.category"), categoryName(id), periods.title(of: .thisMonth))
        case .assets:
            return L10n("Assistant.starter.assets")
        case .due:
            return L10n("Assistant.starter.due")
        case .debts:
            return L10n("Assistant.starter.debts")
        case .goals:
            return L10n("Assistant.starter.goals")
        case .example(.lunch):
            return L10n("Assistant.example.lunch")
        case .example(.salary):
            return L10n("Assistant.example.salary")
        }
    }
    
    private func title(of spec: FollowUpSpec) -> String {
        switch spec {
        case .group(.place): L10n("Assistant.byPlace")
        case .group(.month): L10n("Assistant.byMonth")
        case .group(.day): L10n("Assistant.byDay")
        case .group(.week): L10n("Assistant.byWeek")
        case .group(.weekday): L10n("Assistant.byWeekday")
        case .group(.category), .group(.none): L10n("Assistant.byCategory")
        case .previous: L10n("Assistant.previous")
        case .preset(let preset): periods.title(of: preset)
        case .why: L10n("Assistant.why")
        case .explain: L10n("Assistant.explain")
        case .review(let month): reviewTitle(month)
        }
    }
    
    private func reviewTitle(_ month: String) -> String {
        String(format: L10n("Assistant.starter.review"), monthTitle(month))
    }
    
    private func monthTitle(_ month: String) -> String {
        FactFormatter(locale: locale, calendar: calendar).string(.month(month))
    }
    
    private func categoryName(_ id: UUID) -> String {
        categories.category(id: id)?.title ?? L10n("Chat.noCategory")
    }
}
