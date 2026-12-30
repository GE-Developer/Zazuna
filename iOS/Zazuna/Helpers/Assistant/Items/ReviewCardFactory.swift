//
//  ReviewCardFactory.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
struct ReviewCardFactory {
    private var money: CashflowFormatter {
        CashflowFormatter(calendar: calendar, locale: locale)
    }
    
    let locale: Locale
    let calendar: Calendar
    let now: Date
    let ages: CardAgeFormatter
    
    private let categories = CategoryStore.shared
    private let spends = SpendStore.shared
    private let incomes = SpendStore.incomes
    private let payments = PaymentStore.shared
    private let searchedMonths = 12
    
    func item(for card: ReviewCard, id: UUID) -> ReviewCardItem {
        let start = date(ofMonth: card.month) ?? now
        let month = card.months.last { $0.start == card.month }
        let title = L10n("Assistant.spent")
        let period = name(of: start).capitalizedFirst(with: locale)
        let total = month.map { money.plain($0.outgoing, code: card.baseCode) }
        let comparison = month.flatMap { comparisonText($0, start: start, in: card) }
        let emptyText = String(format: L10n("Assistant.reviewEmpty"), name(of: start))
        
        return ReviewCardItem(
            id: id,
            summary: total.map { [period, "\(title) \($0.spokenText)", comparison].compactMap(\.self).joined(separator: ", ") } ?? emptyText,
            title: title,
            period: CardPeriodItem(title: period),
            total: total,
            notes: [comparison, CostSummary.excludedText(count: month?.excludedCount ?? 0)].compactMap(\.self),
            figures: month.map { figures(of: $0, code: card.baseCode) } ?? [],
            categories: month.flatMap { shares(of: $0, start: start, period: period, code: card.baseCode) },
            recordsHint: L10n("Assistant.records.hint"),
            emptyText: month == nil ? emptyText : nil,
            months: month == nil ? nearestMonths(to: start) : [],
            ageText: month.flatMap { _ in ages.text(for: card.day) },
            againTitle: L10n("Assistant.reviewAgain"),
            question: question(about: start)
        )
    }
    
    // MARK: - Figures
    
    private func comparisonText(_ month: ReviewMonth, start: Date, in card: ReviewCard) -> String? {
        let history = card.months.compactMap { earlier in
            date(ofMonth: earlier.start).map { (start: $0, outgoing: earlier.outgoing) }
        }
        guard let usual = UsualSpending(before: start, history: history, calendar: calendar) else { return nil }
        
        let difference = month.outgoing.rounded - usual.amount.rounded
        let amount = money.plain(abs(difference), code: card.baseCode).full
        
        if let onlyMonth = usual.onlyMonth {
            guard difference != 0 else { return nil }
            return String(format: difference < 0 ? L10n("Chat.compare.less") : L10n("Chat.compare.more"), amount, name(of: onlyMonth))
        }
        
        guard difference != 0 else { return L10n("Chat.usual.same") }
        return String(format: difference < 0 ? L10n("Chat.usual.less") : L10n("Chat.usual.more"), amount)
    }
    
    private func figures(of month: ReviewMonth, code: String) -> [CardFigureItem] {
        let amounts = [(title: L10n("Income.title"), amount: month.income), (title: L10n("Goals.split"), amount: month.setAside)]
        
        return amounts.enumerated().filter { $0.element.amount.rounded > 0 }.map { index, figure in
            CardFigureItem(id: index, title: figure.title, amount: money.plain(figure.amount, code: code))
        }
    }
    
    // MARK: - Categories
    
    private func shares(of month: ReviewMonth, start: Date, period: String, code: String) -> ShareListItem? {
        let paid = month.amounts.filter { $0.kind != .income }.map { amount in
            (FlowKey(kind: amount.kind, categoryID: categories.category(id: amount.categoryID)?.id), amount.amount)
        }
        let lines = Dictionary(paid, uniquingKeysWith: +).map { line(of: $0.key, amount: $0.value, start: start, period: period) }
        return ShareListFactory(locale: locale) { money.plain($0, code: code) }.item(for: lines)
    }
    
    private func line(of key: FlowKey, amount: Decimal, start: Date, period: String) -> ShareLine {
        let category = categories.category(id: key.categoryID)
        let end = calendar.date(byAdding: DateComponents(month: 1, day: -1), to: start) ?? start
        
        return ShareLine(
            id: "\(key.kind.rawValue)-\(key.shareID)",
            title: category?.title ?? PaymentCategory.noCategoryTitle,
            kind: key.kind,
            category: category,
            amount: amount,
            route: category.map { category in
                RecordsRoute(title: category.title, period: period, query: SearchQuery(
                    kinds: [key.kind],
                    categoryIDs: [category.id],
                    from: calendar.dayString(from: start),
                    to: calendar.dayString(from: end)
                ))
            }
        )
    }
    
    // MARK: - Months
    
    private func date(ofMonth month: String) -> Date? {
        calendar.date(fromDay: month + "-01")
    }
    
    private func name(of month: Date) -> String {
        FactFormatter(locale: locale, calendar: calendar).string(.month(calendar.monthString(from: month)))
    }
    
    private func question(about month: Date) -> String {
        String(format: L10n("Assistant.starter.review"), name(of: month))
    }
    
    // MARK: - Nearest months
    
    private func nearestMonths(to month: Date) -> [ReviewMonthItem] {
        let current = calendar.monthStart(of: now)
        let months = Set(spends.months + incomes.months + chargeMonths(around: month)).filter { $0 < current }
        let nearest = [months.filter { $0 < month }.max(), months.filter { $0 > month }.min()].compactMap(\.self)
        return nearest.enumerated().map { ReviewMonthItem(id: $0.offset, title: name(of: $0.element), question: question(about: $0.element)) }
    }
    
    private func chargeMonths(around month: Date) -> [Date] {
        guard
            let start = calendar.date(byAdding: .month, value: -searchedMonths, to: month),
            let end = calendar.date(byAdding: .month, value: searchedMonths, to: month)
        else { return [] }
        
        let recurrence = RecurrenceCalculator(calendar: calendar)
        return payments.payments.flatMap { recurrence.dueDates(for: $0, from: start, until: end) }.map { calendar.monthStart(of: $0) }
    }
}
