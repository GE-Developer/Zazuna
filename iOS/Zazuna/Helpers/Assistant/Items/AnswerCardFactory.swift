//
//  AnswerCardFactory.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
struct AnswerCardFactory {
    private typealias Filter = (name: String, isExcept: Bool, query: SearchQuery)
    
    private var money: MoneyFormatter {
        MoneyFormatter(locale: locale)
    }
    
    private var periods: CardPeriodFormatter {
        CardPeriodFormatter(locale: locale, calendar: calendar, now: now)
    }
    
    let locale: Locale
    let calendar: Calendar
    let now: Date
    let rows: CardRowFactory
    let ops: CardOpFactory
    let ages: CardAgeFormatter
    
    private let categories = CategoryStore.shared
    private let presets: [SearchPreset] = [.thisMonth, .lastMonth, .lastThreeMonths, .thisYear, .allTime]
    private let foundCount = 5
    private let latestCount = 3
    
    func item(for card: SearchCard, id: UUID) -> AnswerCardItem {
        let day = calendar.date(fromDay: card.day) ?? now
        let span = periods.span(of: card.query, on: day)
        let query = periods.dated(card.query, on: day)
        let side = card.isIncome ? L10n("Assistant.received") : L10n("Assistant.spent")
        let title = card.query.isRanking ? card.query.sort.map { self.title(of: $0) } ?? side : side
        let isEmpty = card.query.isRanking ? card.records.isEmpty && card.groups.isEmpty : card.count == 0 && (card.comparison?.total ?? 0) == 0
        let total = isEmpty || card.query.isRanking ? nil : strings(card.total, in: card)
        let comparison = card.comparison.map { comparisonText($0, card: card) }
        let emptyText = isEmpty ? L10n("Chat.nothingFound") : nil
        let all = RecordsRoute(title: side, period: periods.title(from: span.from, to: span.to, day: day), query: recordsQuery(query, isIncome: card.isIncome))
        let lines = lines(of: card)
        let shares = card.query.group == .category && card.comparison == nil ? shares(of: lines, card: card, all: all, day: day) : nil
        let records = lines.isEmpty ? shownRecords(of: card) : []
        
        return AnswerCardItem(
            id: id,
            summary: emptyText ?? [[title, total?.spokenText].compactMap(\.self).joined(separator: " "), all.period, comparison].compactMap(\.self).joined(separator: ", "),
            title: title,
            total: total,
            period: CardPeriodItem(title: all.period, hint: L10n("Chat.period.hint"), presets: presetChips(of: query, span: span)),
            notes: [comparison, CostSummary.excludedText(count: card.missingRates)].compactMap(\.self),
            figures: figures(of: card),
            filters: filterChips(of: query, baseCode: card.baseCode),
            categories: shares,
            groups: shares == nil ? lines.map { group(of: $0, card: card, all: all, day: day) } : [],
            moreTitle: String(format: L10n("Assistant.showAll"), max(lines.count, records.count)),
            rows: rows.items(for: records),
            all: card.recordCount > records.count ? RecordsLink(title: L10n("\(card.recordCount) Assistant.allRecords"), route: all) : nil,
            recordsHint: L10n("Assistant.records.hint"),
            emptyText: emptyText,
            refresh: refresh(query, span: span, day: day, card: card)
        )
    }
    
    private func title(of sort: SearchSort) -> String {
        switch sort {
        case .largest: L10n("Chat.sort.largest")
        case .smallest: L10n("Chat.sort.smallest")
        case .newest: L10n("Chat.sort.newest")
        case .oldest: L10n("Chat.sort.oldest")
        case .frequent: L10n("Chat.sort.frequent")
        }
    }
    
    // MARK: - Chips
    
    private func presetChips(of query: SearchQuery, span: (from: Date, to: Date)) -> [CardChipItem] {
        let selected = presets.first { periods.span(of: $0, on: now) == span }
        
        return presets.enumerated().compactMap { index, preset in
            ops.search(periods.dated(query, as: preset)).map { CardChipItem(id: index, title: periods.title(of: preset), op: $0, isSelected: preset == selected) }
        }
    }
    
    private func filterChips(of query: SearchQuery, baseCode: String) -> [CardChipItem] {
        let kinds = query.kinds.map { kind -> Filter in
            (name: kind.pluralTitle, isExcept: false, query: edited(query) { $0.kinds.removeAll { $0 == kind } })
        }
        let limitCode = query.currency.nonEmpty ?? baseCode
        let categories = query.categoryIDs.map { id -> Filter in
            (name: self.categories.category(id: id)?.title ?? L10n("Chat.noCategory"), isExcept: query.except, query: loosened(query) { $0.categoryIDs.removeAll { $0 == id } })
        }
        let payments = query.paymentIDs.map { id -> Filter in
            (name: rows.item(for: .payment(id)).name.nonEmpty ?? L10n("Assistant.deleted"), isExcept: query.except, query: loosened(query) { $0.paymentIDs.removeAll { $0 == id } })
        }
        let words = query.words.map { word -> Filter in
            (name: String(format: L10n("Chat.filter.word"), word), isExcept: query.except, query: loosened(query) { $0.words.removeAll { $0 == word } })
        }
        let least = query.minAmount.map { amount -> Filter in
            (name: String(format: L10n("Assistant.atLeast"), money.trimmedStrings(amount, code: limitCode).full), isExcept: false, query: loosened(query) { $0.minAmount = nil })
        }
        let most = query.maxAmount.map { amount -> Filter in
            (name: String(format: L10n("Assistant.upTo"), money.trimmedStrings(amount, code: limitCode).full), isExcept: false, query: loosened(query) { $0.maxAmount = nil })
        }
        
        let filters = kinds + categories + payments + words + [least, most].compactMap(\.self)
        return filters.enumerated().compactMap { index, filter in
            ops.search(filter.query).map { op in
                CardChipItem(
                    id: index,
                    title: filter.isExcept ? String(format: L10n("Assistant.except"), filter.name) : filter.name,
                    label: String(format: L10n("Chat.filter.remove"), filter.name),
                    op: op
                )
            }
        }
    }
    
    private func refresh(_ query: SearchQuery, span: (from: Date, to: Date), day: Date, card: SearchCard) -> CardRefreshItem? {
        let end = periods.refreshedEnd(from: span.from, to: span.to, day: day)
        let added = calendar.dateComponents([.day], from: span.to, to: end).day ?? 0
        let refreshed = edited(query) {
            $0.to = calendar.dayString(from: end)
            $0.compareTo = later($0.compareTo, by: added)
            if query.compareTo < query.from, $0.compareTo >= query.from {
                $0.compareFrom = ""
                $0.compareTo = ""
            }
        }
        return ages.refresh(day: card.day, op: ops.search(refreshed))
    }
    
    private func later(_ day: String, by days: Int) -> String {
        guard let date = calendar.date(fromDay: day), let moved = calendar.date(byAdding: .day, value: days, to: date) else { return day }
        return calendar.dayString(from: moved)
    }
    
    private func loosened(_ query: SearchQuery, change: (inout SearchQuery) -> Void) -> SearchQuery {
        edited(edited(query, change: change)) {
            $0.except = $0.except && $0.hasSubject
            $0.currency = $0.hasLimits ? $0.currency : ""
        }
    }
    
    private func edited(_ query: SearchQuery, change: (inout SearchQuery) -> Void) -> SearchQuery {
        var query = query
        change(&query)
        return query
    }
    
    // MARK: - Figures
    
    private func figures(of card: SearchCard) -> [CardFigureItem] {
        let income = card.income.map { (title: L10n("Income.title"), amount: strings($0, in: card)) }
        let converted = card.converted.map { value in
            (title: name(ofCurrency: value.code), amount: CardValueFormatter(locale: locale, calendar: calendar).strings(value))
        }
        return [income, converted].compactMap(\.self).enumerated().map { CardFigureItem(id: $0.offset, title: $0.element.title, amount: $0.element.amount) }
    }
    
    private func name(ofCurrency code: String) -> String {
        locale.localizedString(forCurrencyCode: code)?.capitalizedFirst(with: locale) ?? code
    }
    
    private func strings(_ amount: Decimal, in card: SearchCard) -> MoneyStrings {
        money.trimmedStrings(amount, code: card.baseCode)
    }
    
    private func rounded(_ amount: Decimal, in card: SearchCard) -> Decimal {
        amount.rounded(fractionDigits: CurrencyDigits.fractionDigits(of: card.baseCode))
    }
    
    private func comparisonText(_ comparison: SearchComparison, card: SearchCard) -> String {
        let difference = rounded(card.total - comparison.total, in: card)
        let period = comparisonPeriod(comparison)
        guard difference != 0 else { return String(format: L10n("Compare.same"), period) }
        return String(format: difference < 0 ? L10n("Chat.compare.less") : L10n("Chat.compare.more"), strings(abs(difference), in: card).full, period)
    }
    
    private func comparisonPeriod(_ comparison: SearchComparison) -> String {
        guard let from = calendar.date(fromDay: comparison.from), let to = calendar.date(fromDay: comparison.to) else { return "" }
        return periods.title(from: from, to: to, day: now)
    }
    
    // MARK: - Groups
    
    private func lines(of card: SearchCard) -> [SearchGroupLine] {
        guard !card.groups.isEmpty, !card.query.isRanking else { return card.groups }
        
        let hidden = card.groupCount - card.groups.count
        let isCompared = card.groups.contains { $0.compareTotal != nil }
        let groups = isCompared ? card.groups.sorted { abs(change(of: $0)) > abs(change(of: $1)) } : card.groups
        let earlier = isCompared ? card.comparison.map { $0.total - groups.reduce(0) { $0 + ($1.compareTotal ?? 0) } } : nil
        let others = SearchGroupLine(
            key: CostShare.otherID,
            label: card.query.group == .category && hidden > 0 ? L10n("\(hidden) Assistant.moreCategories") : L10n("Goals.others"),
            total: rounded(card.total - groups.reduce(0) { $0 + $1.total }, in: card),
            count: card.count - groups.reduce(0) { $0 + $1.count },
            compareTotal: earlier.map { rounded($0, in: card) }
        )
        
        return others.total > 0 || (others.compareTotal ?? 0) > 0 ? groups + [others] : groups
    }
    
    private func shares(of lines: [SearchGroupLine], card: SearchCard, all: RecordsRoute, day: Date) -> ShareListItem? {
        ShareListFactory(locale: locale) { strings($0, in: card) }.item(for: lines.map { line in
            let category = category(of: line)
            
            return ShareLine(
                id: line.key,
                title: title(of: line, card: card),
                kind: category?.kind,
                category: category,
                amount: line.total,
                route: route(of: line, card: card, all: all, day: day)
            )
        }, isIncome: card.isIncome)
    }
    
    private func group(of line: SearchGroupLine, card: SearchCard, all: RecordsRoute, day: Date) -> CardGroupItem {
        let category = category(of: line)
        
        return CardGroupItem(
            id: line.key,
            title: title(of: line, card: card),
            subtitle: L10n("\(line.count) Chat.records"),
            amount: strings(line.total, in: card),
            change: line.compareTotal.map { _ in money.signedStrings(rounded(change(of: line), in: card), code: card.baseCode).full },
            category: category,
            color: card.query.group == .category ? .category(index: category?.colorIndex) : nil,
            isIncome: card.isIncome,
            route: route(of: line, card: card, all: all, day: day)
        )
    }
    
    private func change(of line: SearchGroupLine) -> Decimal {
        line.total - (line.compareTotal ?? 0)
    }
    
    private func title(of line: SearchGroupLine, card: SearchCard) -> String {
        switch card.query.group {
        case .category:
            category(of: line)?.title ?? (line.label.isEmpty ? PaymentCategory.noCategoryTitle : line.label)
        case .month:
            calendar.date(fromDay: line.key + "-01").map { SpendDateFormatter(calendar: calendar, locale: locale).monthTitle($0, today: now) } ?? line.label
        case .day:
            calendar.date(fromDay: line.key).map { SpendDateFormatter(calendar: calendar, locale: locale).dayTitle($0, today: now) } ?? line.label
        case .week:
            week(of: line).map { periods.text(from: $0.from, to: $0.to) } ?? line.label
        case .weekday:
            weekday(of: line) ?? line.label
        case .none, .place:
            line.label
        }
    }
    
    private func week(of line: SearchGroupLine) -> (from: Date, to: Date)? {
        guard let start = calendar.date(fromDay: line.key), let end = calendar.date(byAdding: .day, value: 6, to: start) else { return nil }
        return (from: start, to: end)
    }
    
    private func weekday(of line: SearchGroupLine) -> String? {
        var calendar = calendar
        calendar.locale = locale
        
        let names = calendar.standaloneWeekdaySymbols
        guard let number = Int(line.key), names.indices.contains(number - 1) else { return nil }
        return names[number - 1].capitalizedFirst(with: locale)
    }
    
    private func category(of line: SearchGroupLine) -> PaymentCategory? {
        categories.category(id: UUID(uuidString: line.key))
    }
    
    // MARK: - Records
    
    private func shownRecords(of card: SearchCard) -> [TargetRef] {
        guard !card.query.isRanking else { return card.records }
        return Array(card.records.prefix(card.query.intent == .find ? foundCount : latestCount))
    }
    
    private func recordsQuery(_ query: SearchQuery, isIncome: Bool) -> SearchQuery {
        edited(query) {
            if query.sort == .frequent {
                $0.kinds = isIncome ? [.income] : [.spending]
            } else if query.ranksAmounts {
                $0.kinds = sides(of: query, isIncome: isIncome)
            }
            $0.intent = .total
            $0.compareFrom = ""
            $0.compareTo = ""
            $0.group = .none
            $0.sort = nil
            $0.limit = 0
            $0.skip = 0
            $0.toCurrency = ""
        }
    }
    
    private func sides(of query: SearchQuery, isIncome: Bool) -> [CategoryKind] {
        (query.kinds.isEmpty ? CategoryKind.allCases : query.kinds).filter { ($0 == .income) == isIncome }
    }
    
    private func route(of line: SearchGroupLine, card: SearchCard, all: RecordsRoute, day: Date) -> RecordsRoute? {
        guard line.count > 0, all.query.paymentIDs.isEmpty else { return nil }
        
        switch card.query.group {
        case .category:
            return category(of: line).map { category in
                RecordsRoute(title: category.title, period: all.period, query: edited(all.query) {
                    $0.kinds = [category.kind]
                    $0.categoryIDs = [category.id]
                })
            }
        case .month:
            guard
                let start = calendar.date(fromDay: line.key + "-01"),
                let end = calendar.date(byAdding: DateComponents(month: 1, day: -1), to: start)
            else { return nil }
            
            return route(from: calendar.dayString(from: start), to: calendar.dayString(from: end), card: card, all: all, day: day)
        case .week:
            return week(of: line).flatMap { route(from: calendar.dayString(from: $0.from), to: calendar.dayString(from: $0.to), card: card, all: all, day: day) }
        case .day:
            return route(from: line.key, to: line.key, card: card, all: all, day: day)
        case .none, .place, .weekday:
            return nil
        }
    }
    
    private func route(from start: String, to end: String, card: SearchCard, all: RecordsRoute, day: Date) -> RecordsRoute? {
        guard let from = calendar.date(fromDay: max(start, all.query.from)), let to = calendar.date(fromDay: min(end, all.query.to)) else { return nil }
        
        let sides = sides(of: all.query, isIncome: card.isIncome)
        return RecordsRoute(title: all.title, period: periods.title(from: from, to: to, day: day), query: edited(all.query) {
            $0.kinds = sides
            $0.from = calendar.dayString(from: from)
            $0.to = calendar.dayString(from: to)
        })
    }
}
