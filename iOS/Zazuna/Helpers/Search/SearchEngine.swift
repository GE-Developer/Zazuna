//
//  SearchEngine.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct SearchEngine: Sendable {
    private struct Span {
        let from: Date
        let to: Date
    }
    
    private struct Filter {
        let query: SearchQuery
        let kinds: Set<CategoryKind>
        let categories: Set<UUID>
        let payments: Set<UUID>
        let matcher: RecordMatcher
        let titled: Set<UUID>
        let purposed: Set<UUID>
        let currency: CurrencySnapshot
        
        init(_ query: SearchQuery, data: SearchData) {
            self.query = query
            kinds = Set(query.kinds)
            categories = Set(query.categoryIDs)
            payments = Set(query.paymentIDs)
            let matcher = RecordMatcher(words: query.words)
            self.matcher = matcher
            titled = Set(data.categoryNames.filter { matcher.matches([$0.value]) }.keys)
            purposed = Set(data.payments.filter { matcher.matches([$0.purpose]) }.map(\.id))
            currency = data.currency
        }
        
        func accepts(_ record: SearchRecord) -> Bool {
            let isPayment = record.chargeDay != nil
            let isNamed = isPayment && payments.contains(record.recordID)
            guard !isPayment || query.sort != .frequent, isWithinLimits(record) else { return false }
            
            let isWanted = kinds.isEmpty || kinds.contains(record.kind)
            let isInCategory = record.categoryID.map { categories.contains($0) } ?? false
            guard !query.except else {
                return isWanted && !isNamed && !isInCategory && !hasWord(record)
            }
            
            let hasOther = !categories.isEmpty || !matcher.isEmpty
            return isNamed || (isWanted && (payments.isEmpty || hasOther) && (categories.isEmpty || isInCategory) && (matcher.isEmpty || hasWord(record)))
        }
        
        private func hasWord(_ record: SearchRecord) -> Bool {
            let isPurposed = record.chargeDay != nil && purposed.contains(record.recordID)
            return isPurposed || record.categoryID.map { titled.contains($0) } == true || matcher.matches([record.name])
        }
        
        private func isWithinLimits(_ record: SearchRecord) -> Bool {
            guard query.hasLimits else { return true }
            guard let amount = comparedAmount(of: record) else { return false }
            return (query.minAmount.map { amount >= $0 } ?? true) && (query.maxAmount.map { amount <= $0 } ?? true)
        }
        
        private func comparedAmount(of record: SearchRecord) -> Decimal? {
            let code = query.currency.nonEmpty ?? currency.baseCode
            guard record.code != code else { return record.amount }
            return record.base.flatMap { currency.convert($0, from: currency.baseCode, to: code) }
        }
    }
    
    var beginning: Date {
        calendar.date(byAdding: .year, value: -allTimeYears, to: calendar.startOfDay(for: today)) ?? today
    }
    
    let calendar: Calendar
    let today: Date
    
    private let allTimeYears = 20
    private let weekLength = 7
    private let noCategoryID = "none"
    
    func run(_ query: SearchQuery, data: SearchData) -> SearchResult {
        let main = span(of: query)
        let compare = compareSpan(of: query, main: main)
        let candidates = records(
            spends: data.spends + data.incomes,
            payments: data.payments,
            in: window(main, compare),
            baseCode: data.currency.baseCode,
            convert: data.currency.conversion,
            category: { data.categories.category(id: $0, kind: $1)?.id }
        )
        let filter = Filter(query, data: data)
        let found = period(main, records: candidates, filter: filter)
        let earlier = compare.map { period($0, records: candidates, filter: filter) }
        
        return SearchResult(
            main: found,
            compare: earlier,
            groups: groups(
                of: found.side,
                compare: earlier?.side(income: found.isIncome(for: query.kinds)),
                by: query.isRanking && query.sort == .frequent ? .place : query.group,
                sort: query.sort
            ),
            entries: query.isRanking ? query.sort.map { entries(of: found, by: $0) } ?? [] : []
        )
    }
    
    func window(of query: SearchQuery) -> DateInterval {
        let main = span(of: query)
        return window(main, compareSpan(of: query, main: main))
    }
    
    func previousSpan(start: Date, stop: Date) -> (from: Date, to: Date)? {
        let startsOnFirstDay = calendar.component(.day, from: start) == 1
        return startsOnFirstDay ? previousWholeMonths(start: start, stop: stop) : previousSameLength(start: start, stop: stop)
    }
    
    // MARK: - Periods
    
    private func span(of query: SearchQuery) -> Span {
        if let preset = query.preset {
            return span(of: preset)
        }
        
        let parser = AIValueParser(calendar: calendar)
        let end = calendar.startOfDay(for: today)
        let to = parser.day(from: query.to) ?? end
        let from = parser.day(from: query.from) ?? min(beginning, to)
        return Span(from: from, to: max(to, from))
    }
    
    private func span(of preset: SearchPreset) -> Span {
        let day = calendar.startOfDay(for: today)
        let month = calendar.monthStart(of: day)
        
        return switch preset {
        case .thisMonth:
            Span(from: month, to: day)
        case .lastMonth:
            Span(
                from: calendar.date(byAdding: .month, value: -1, to: month) ?? month,
                to: calendar.date(byAdding: .day, value: -1, to: month) ?? day
            )
        case .lastThreeMonths:
            Span(from: calendar.date(byAdding: .month, value: -2, to: month) ?? month, to: day)
        case .thisYear:
            Span(from: calendar.dateInterval(of: .year, for: day)?.start ?? month, to: day)
        case .allTime:
            Span(from: beginning, to: day)
        }
    }
    
    private func compareSpan(of query: SearchQuery, main: Span) -> Span? {
        guard query.intent == .compare, query.preset != .allTime else { return nil }
        
        let parser = AIValueParser(calendar: calendar)
        if query.preset == nil, let from = parser.day(from: query.compareFrom), let to = parser.day(from: query.compareTo) {
            return Span(from: min(from, to), to: max(from, to))
        }
        
        return previousSpan(start: main.from, stop: main.to).map { Span(from: $0.from, to: $0.to) }
    }
    
    private func window(_ main: Span, _ compare: Span?) -> DateInterval {
        let from = min(main.from, compare?.from ?? main.from)
        let to = max(main.to, compare?.to ?? main.to)
        return DateInterval(start: from, end: dayAfter(to))
    }
    
    private func previousWholeMonths(start: Date, stop: Date) -> (from: Date, to: Date)? {
        let months = (calendar.dateComponents([.month], from: start, to: stop).month ?? 0) + 1
        guard let from = calendar.date(byAdding: .month, value: -months, to: start),
              let shifted = calendar.date(byAdding: .month, value: -months, to: stop) else { return nil }
        if isLastDayOfMonth(stop), let monthStart = calendar.dateInterval(of: .month, for: shifted)?.start,
           let lastDay = calendar.date(byAdding: DateComponents(month: 1, day: -1), to: monthStart) {
            return (from, lastDay)
        }
        return (from, shifted)
    }
    
    private func previousSameLength(start: Date, stop: Date) -> (from: Date, to: Date)? {
        guard let length = calendar.dateComponents([.day], from: start, to: stop).day,
              let to = calendar.date(byAdding: .day, value: -1, to: start),
              let from = calendar.date(byAdding: .day, value: -length, to: to) else { return nil }
        return (from, to)
    }
    
    private func isLastDayOfMonth(_ day: Date) -> Bool {
        calendar.date(byAdding: .day, value: 1, to: day).map { calendar.component(.day, from: $0) == 1 } ?? false
    }
    
    private func dayAfter(_ day: Date) -> Date {
        calendar.date(byAdding: .day, value: 1, to: day) ?? day
    }
    
    // MARK: - Records
    
    private func records(
        spends: [Spend],
        payments: [Payment],
        in window: DateInterval,
        baseCode: String,
        convert: TotalsCalculator.Conversion,
        category: (UUID?, CategoryKind) -> UUID?
    ) -> [SearchRecord] {
        let calculator = SpendCalculator()
        let journal = spends.filter { $0.day >= window.start && $0.day < window.end }.map { spend in
            let kind = spend.kind.categoryKind
            
            return SearchRecord(
                recordID: spend.id,
                chargeDay: nil,
                day: spend.day,
                name: spend.note,
                amount: spend.amount,
                code: spend.currencyCode,
                base: calculator.baseAmount(of: spend, baseCode: baseCode, convert: convert),
                kind: kind,
                categoryID: category(spend.categoryID, kind)
            )
        }
        let billable = MonthBalanceCalculator(calendar: calendar).billable(window, today: today)
        let dues = billable.map { interval in
            payments.flatMap { charges(of: $0, in: interval, convert: convert, category: category) }
        }
        
        return (journal + (dues ?? [])).sorted { $0.day > $1.day }
    }
    
    private func charges(
        of payment: Payment,
        in interval: DateInterval,
        convert: TotalsCalculator.Conversion,
        category: (UUID?, CategoryKind) -> UUID?
    ) -> [SearchRecord] {
        let totals = TotalsCalculator(calendar: calendar)
        let kind = CategoryKind(payment.kind)
        let dates = RecurrenceCalculator(calendar: calendar).dueDates(for: payment, from: interval.start, until: interval.end)
        
        return dates.compactMap { date in
            guard let price = payment.price(on: date, calendar: calendar) else { return nil }
            
            let billed = totals.billed(of: payment, on: [date], convert: convert)
            return SearchRecord(
                recordID: payment.id,
                chargeDay: calendar.dayString(from: date),
                day: date,
                name: payment.name,
                amount: price,
                code: payment.currencyCode,
                base: billed.excludedCount == 0 ? billed.amount : nil,
                kind: kind,
                categoryID: category(payment.categoryID, kind)
            )
        }
    }
    
    private func period(_ span: Span, records: [SearchRecord], filter: Filter) -> SearchPeriod {
        let end = dayAfter(span.to)
        return SearchPeriod(
            from: span.from,
            to: span.to,
            records: records.filter { $0.day >= span.from && $0.day < end && filter.accepts($0) }
        )
    }
    
    // MARK: - Ranking
    
    func entries(of records: [SearchRecord], by sort: SearchSort) -> [SearchEntry] {
        switch sort {
        case .newest: records.map { single($0) }
        case .oldest: records.reversed().map { single($0) }
        case .largest, .smallest: ranked(records, by: sort)
        case .frequent: []
        }
    }
    
    private func entries(of period: SearchPeriod, by sort: SearchSort) -> [SearchEntry] {
        entries(of: [.largest, .smallest].contains(sort) ? period.side : period.records, by: sort)
    }
    
    private func single(_ record: SearchRecord) -> SearchEntry {
        SearchEntry(record: record, times: 1, total: record.base ?? 0)
    }
    
    private func ranked(_ records: [SearchRecord], by sort: SearchSort) -> [SearchEntry] {
        let charges = Dictionary(grouping: records.filter { $0.chargeDay != nil }, by: \.recordID).values.compactMap { charges in
            charges.min { isAhead($0, $1, by: sort) }.map { SearchEntry(record: $0, times: charges.count, total: total(charges)) }
        }
        let singles = records.filter { $0.chargeDay == nil }.map { single($0) }
        
        return (singles + charges).sorted { isAhead($0.record, $1.record, by: sort) }
    }
    
    private func isAhead(_ first: SearchRecord, _ second: SearchRecord, by sort: SearchSort) -> Bool {
        switch (first.base, second.base) {
        case let (one?, other?) where one != other: (one > other) == (sort == .largest)
        case (_?, nil): true
        case (nil, _?): false
        default: (first.day, first.id) > (second.day, second.id)
        }
    }
    
    // MARK: - Groups
    
    private func groups(of current: [SearchRecord], compare earlier: [SearchRecord]?, by grouping: SearchGrouping, sort: SearchSort?) -> [SearchGroup] {
        switch grouping {
        case .none:
            return []
        case .category:
            return ranked(compared(current, with: earlier) { $0.categoryID }.map { id, records, before in
                group(id: id?.uuidString ?? noCategoryID, records: records, earlier: before, categoryID: id)
            }, by: sort)
        case .place:
            let named = current.filter { !$0.name.searchKey.isEmpty }
            let earlierNamed = earlier?.filter { !$0.name.searchKey.isEmpty }
            return ranked(compared(named, with: earlierNamed) { $0.name.searchKey }.map { key, records, before in
                group(id: key, records: records, earlier: before, name: records.first?.name ?? before?.first?.name)
            }, by: sort)
        case .month:
            return dated(current, by: sort) { calendar.monthStart(of: $0) }
        case .week:
            return dated(current, by: sort) { calendar.dateInterval(of: .weekOfYear, for: $0)?.start ?? $0 }
        case .day:
            return dated(current, by: sort) { $0 }
        case .weekday:
            let days = Dictionary(grouping: current) { calendar.component(.weekday, from: $0.day) }
                .map { (order: ($0.key - calendar.firstWeekday + weekLength) % weekLength, group: group(id: String($0.key), records: $0.value, earlier: nil)) }
                .sorted { $0.order < $1.order }
                .map(\.group)
            return sort.map { ranked(days, by: $0) } ?? days
        }
    }
    
    private func dated(_ records: [SearchRecord], by sort: SearchSort?, start: (Date) -> Date) -> [SearchGroup] {
        let groups = Dictionary(grouping: records) { start($0.day) }
            .map { group(id: calendar.dayString(from: $0.key), records: $0.value, earlier: nil, start: $0.key) }
        
        switch sort {
        case .newest?, nil: return groups.sorted { $0.id > $1.id }
        case .oldest?: return groups.sorted { $0.id < $1.id }
        case .largest?, .smallest?, .frequent?: return ranked(groups, by: sort)
        }
    }
    
    private func compared<Key: Hashable>(
        _ records: [SearchRecord],
        with earlier: [SearchRecord]?,
        by key: (SearchRecord) -> Key
    ) -> [(key: Key, records: [SearchRecord], earlier: [SearchRecord]?)] {
        let current = Dictionary(grouping: records, by: key)
        let previous = Dictionary(grouping: earlier ?? [], by: key)
        
        return Set(current.keys).union(previous.keys).map { id in
            (key: id, records: current[id] ?? [], earlier: earlier == nil ? nil : previous[id] ?? [])
        }
    }
    
    private func group(
        id: String,
        records: [SearchRecord],
        earlier: [SearchRecord]?,
        categoryID: UUID? = nil,
        start: Date? = nil,
        name: String? = nil
    ) -> SearchGroup {
        SearchGroup(
            id: id,
            categoryID: categoryID,
            start: start,
            name: name,
            total: total(records),
            count: records.count,
            compareTotal: earlier.map { total($0) }
        )
    }
    
    private func ranked(_ groups: [SearchGroup], by sort: SearchSort?) -> [SearchGroup] {
        groups.sorted { first, second in
            if sort == .frequent, first.count != second.count { return first.count > second.count }
            guard first.total == second.total else { return (first.total > second.total) == (sort != .smallest) }
            guard first.compareTotal == second.compareTotal else { return (first.compareTotal ?? 0) > (second.compareTotal ?? 0) }
            return first.id < second.id
        }
    }
    
    private func total(_ records: [SearchRecord]) -> Decimal {
        records.reduce(0) { $0 + ($1.base ?? 0) }
    }
}
