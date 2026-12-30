//
//  SearchTool.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct SearchTool: AssistantTool {
    private static let yearsBack = 20
    private static let yearsAhead = 1
    private static let mostRows = 20
    private static let averagedMonths = 3
    
    private let cardGroupLimit = 31
    private let topRows = 3
    
    static func query(of op: AssistantOp, maps: ContextMaps, incomes: [Spend] = [], today: Date, calendar: Calendar) -> SearchQuery {
        let parser = AIValueParser(calendar: calendar)
        let day = { (text: String) in Self.day(text, parser: parser, today: today, calendar: calendar) }
        let intent = SearchIntent(rawValue: op.intent.rawValue) ?? .total
        let isPaged = op.limit > 0 || op.skip > 0
        let sort = intent == .compare ? nil : op.sort ?? (intent == .find && op.group == .none && isPaged ? .newest : nil)
        let hasPages = sort != nil || (intent != .compare && op.group != .none)
        let minimum = parser.amount(from: op.minAmount)
        let maximum = parser.amount(from: op.maxAmount)
        let isLimited = minimum != nil || maximum != nil
        let currency = parser.code(from: op.currency)
        let query = SearchQuery(
            intent: intent,
            kinds: op.kinds,
            categoryIDs: op.categories.compactMap { maps.categories[$0] },
            paymentIDs: op.payments.compactMap { maps.payments[$0] },
            words: op.words.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty },
            except: op.except,
            from: day(op.from),
            to: day(op.to),
            compareFrom: day(op.compareFrom),
            compareTo: day(op.compareTo),
            minAmount: minimum,
            maxAmount: maximum,
            currency: isLimited ? currency : "",
            toCurrency: parser.code(from: op.toCurrency).nonEmpty ?? (isLimited ? "" : currency),
            sort: sort,
            limit: hasPages ? min(max(op.limit, 0), mostRows) : 0,
            skip: hasPages ? max(op.skip, 0) : 0,
            group: op.group
        )
        return dated(query, span: op.span, incomes: incomes, today: calendar.startOfDay(for: today), calendar: calendar)
    }
    
    static func totalMonth(of query: SearchQuery, today: Date, calendar: Calendar) -> Date? {
        guard query.intent != .compare, !query.isRanking else { return nil }
        
        let window = SearchEngine(calendar: calendar, today: today).window(of: query)
        let month = calendar.monthStart(of: window.start)
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: today)) ?? today
        guard window.start == month, window.start < tomorrow, let end = calendar.dateInterval(of: .month, for: month)?.end else { return nil }
        return window.end == end || window.end == tomorrow && tomorrow <= end ? month : nil
    }
    
    func run(_ op: AssistantOp, maps: ContextMaps, snapshot: AssistantSnapshot) -> ToolOutput {
        run(Self.query(of: op, maps: maps, incomes: snapshot.incomes, today: snapshot.today, calendar: snapshot.calendar), snapshot: snapshot)
    }
    
    func run(_ query: SearchQuery, snapshot: AssistantSnapshot) -> ToolOutput {
        let engine = SearchEngine(calendar: snapshot.calendar, today: snapshot.today)
        let data = SearchData(snapshot)
        let result = engine.run(query, data: data)
        let card = card(of: result, query: query, snapshot: snapshot)
        var builder = SearchSectionBuilder(query: query, result: result, snapshot: snapshot, engine: engine, data: data)
        
        return ToolOutput(
            cards: [.search(card)],
            section: builder.build(),
            isEmpty: query.isRanking ? card.records.isEmpty && card.groups.isEmpty : result.main.records.isEmpty && compared(in: result, query: query).isEmpty
        )
    }
    
    func records(of query: SearchQuery, snapshot: AssistantSnapshot) -> SearchRecordList {
        let main = SearchEngine(calendar: snapshot.calendar, today: snapshot.today).run(query, data: SearchData(snapshot)).main
        
        return SearchRecordList(
            refs: main.records.map { ref(of: $0) },
            total: main.total,
            income: income(of: main),
            isIncome: main.isIncomeOnly,
            missingRates: missingRates(in: main.records),
            baseCode: snapshot.currency.baseCode
        )
    }
    
    // MARK: - Card
    
    private func card(of result: SearchResult, query: SearchQuery, snapshot: AssistantSnapshot) -> SearchCard {
        let calendar = snapshot.calendar
        let main = result.main
        let isIncome = main.isIncome(for: query.kinds)
        let isOneSided = query.ranksAmounts || query.sort == .frequent
        let groups = query.page(of: result.groups, upTo: cardGroupLimit).map { line(of: $0, grouping: query.group, snapshot: snapshot) }
        let records = shownRecords(of: result, query: query)
        
        return SearchCard(
            query: query,
            day: calendar.dayString(from: snapshot.today),
            baseCode: snapshot.currency.baseCode,
            isIncome: isIncome,
            total: main.total,
            count: main.side.count,
            recordCount: isOneSided ? main.side.count : main.records.count,
            income: query.isRanking ? nil : income(of: main),
            converted: query.isRanking || main.records.isEmpty ? nil : converted(main.total, to: query.toCurrency, snapshot: snapshot),
            comparison: result.compare.map { compare in
                SearchComparison(from: calendar.dayString(from: compare.from), to: calendar.dayString(from: compare.to), total: compare.total(income: isIncome))
            },
            groups: groups,
            groupCount: result.groups.count,
            records: records.map { ref(of: $0) },
            top: groups.isEmpty ? records.prefix(topRows).map { row(of: $0, snapshot: snapshot) } : groups.prefix(topRows).map { row(of: $0, snapshot: snapshot) },
            missingRates: missingRates(in: (isOneSided ? main.side : main.records) + compared(in: result, query: query))
        )
    }
    
    private func shownRecords(of result: SearchResult, query: SearchQuery) -> [SearchRecord] {
        query.isRanking ? query.page(of: result.entries, upTo: Self.mostRows).map(\.record) : Array(result.main.records.prefix(Self.mostRows))
    }
    
    private func line(of group: SearchGroup, grouping: SearchGrouping, snapshot: AssistantSnapshot) -> SearchGroupLine {
        let key = switch grouping {
        case .month: group.start.map { snapshot.calendar.monthString(from: $0) } ?? group.id
        case .none, .category, .place, .day, .week, .weekday: group.id
        }
        let label = switch grouping {
        case .category: group.categoryID.flatMap { snapshot.categoryNames[$0] } ?? ""
        case .none, .place: group.name ?? ""
        case .month, .day, .week, .weekday: key
        }
        
        return SearchGroupLine(key: key, label: label, total: group.total, count: group.count, compareTotal: group.compareTotal)
    }
    
    private func row(of line: SearchGroupLine, snapshot: AssistantSnapshot) -> SearchTopRow {
        SearchTopRow(name: line.label, amount: MoneyValue(amount: line.total, code: snapshot.currency.baseCode), day: "")
    }
    
    private func row(of record: SearchRecord, snapshot: AssistantSnapshot) -> SearchTopRow {
        SearchTopRow(
            name: record.name.nonEmpty ?? record.categoryID.flatMap { snapshot.categoryNames[$0] } ?? "",
            amount: record.base.map { MoneyValue(amount: $0, code: snapshot.currency.baseCode) } ?? MoneyValue(amount: record.amount, code: record.code),
            day: snapshot.calendar.dayString(from: record.day)
        )
    }
    
    private func ref(of record: SearchRecord) -> TargetRef {
        if let day = record.chargeDay {
            return .charge(payment: record.recordID, day: day)
        }
        
        return record.kind == .income ? .income(record.recordID) : .spend(record.recordID)
    }
    
    // MARK: - Helpers
    
    private func converted(_ amount: Decimal, to code: String, snapshot: AssistantSnapshot) -> MoneyValue? {
        guard !code.isEmpty, code != snapshot.currency.baseCode else { return nil }
        return snapshot.currency.convert(amount, from: snapshot.currency.baseCode, to: code).map { MoneyValue(amount: $0, code: code) }
    }
    
    private func income(of period: SearchPeriod) -> Decimal? {
        period.isIncomeOnly || period.earned <= 0 ? nil : period.earned
    }
    
    private func compared(in result: SearchResult, query: SearchQuery) -> [SearchRecord] {
        result.compare?.side(income: result.main.isIncome(for: query.kinds)) ?? []
    }
    
    private func missingRates(in records: [SearchRecord]) -> Int {
        records.filter { $0.base == nil }.count
    }
    
    private static func dated(_ query: SearchQuery, span: OpSpan?, incomes: [Spend], today: Date, calendar: Calendar) -> SearchQuery {
        var query = query
        let month = calendar.monthStart(of: today)
        let latest = calendar.dayString(from: today)
        
        guard query.from.isEmpty, query.to.isEmpty else { return ended(query, today: today, calendar: calendar) }
        
        switch span {
        case .all?:
            query.preset = .allTime
        case .recent?:
            query.from = calendar.dayString(from: calendar.date(byAdding: .month, value: -averagedMonths, to: month) ?? month)
            query.to = calendar.dayString(from: calendar.date(byAdding: .day, value: -1, to: month) ?? month)
        case .sinceIncome?:
            let received = incomes.filter { $0.day <= today }
            let regular = received.filter { $0.planID != nil }
            guard let day = (regular.isEmpty ? received : regular).map(\.day).max() else { return preset(query) }
            query.from = calendar.dayString(from: day)
            query.to = latest
        case nil:
            guard let current = current(asLongAs: query, today: today, calendar: calendar) else { return preset(query) }
            query.from = calendar.dayString(from: current.from)
            query.to = calendar.dayString(from: current.to)
            return ended(query, today: today, calendar: calendar)
        }
        return query
    }
    
    private static func current(asLongAs query: SearchQuery, today: Date, calendar: Calendar) -> (from: Date, to: Date)? {
        guard
            query.intent == .compare,
            let from = calendar.date(fromDay: query.compareFrom),
            let to = calendar.date(fromDay: query.compareTo),
            let next = calendar.date(byAdding: .day, value: 1, to: to),
            from <= to,
            to < today
        else { return nil }
        
        let isWholeMonths = [from, next].allSatisfy { calendar.component(.day, from: $0) == 1 }
        let unit = isWholeMonths ? Calendar.Component.month : .day
        let count = { (day: Date) in max(calendar.dateComponents([unit], from: from, to: day).value(for: unit) ?? 0, 1) }
        let shift = count(today) / count(next) * count(next)
        guard
            let start = calendar.date(byAdding: unit, value: shift, to: from),
            let end = calendar.date(byAdding: unit, value: shift, to: next).flatMap({ calendar.date(byAdding: .day, value: -1, to: $0) })
        else { return nil }
        
        return (start, end)
    }
    
    private static func previous(of query: SearchQuery, today: Date, calendar: Calendar) -> (from: Date, to: Date)? {
        guard
            query.intent == .compare,
            query.compareFrom.isEmpty || query.compareTo.isEmpty,
            let from = calendar.date(fromDay: query.from),
            let to = calendar.date(fromDay: query.to)
        else { return nil }
        
        return SearchEngine(calendar: calendar, today: today).previousSpan(start: from, stop: to)
    }
    
    private static func ended(_ query: SearchQuery, today: Date, calendar: Calendar) -> SearchQuery {
        var query = query
        let latest = calendar.dayString(from: today)
        let isMainCut = isRunning(from: query.from, to: query.to, today: today, calendar: calendar)
        let isCompareCut = isRunning(from: query.compareFrom, to: query.compareTo, today: today, calendar: calendar)
        if isMainCut, query.to > latest, let previous = previous(of: query, today: today, calendar: calendar) {
            query.compareFrom = calendar.dayString(from: previous.from)
            query.compareTo = calendar.dayString(from: previous.to)
        }
        if isMainCut {
            query.to = latest
        }
        if isCompareCut {
            query.compareTo = latest
        }
        guard isMainCut != isCompareCut else { return query }
        
        let main = (from: query.from, to: query.to)
        let compare = (from: query.compareFrom, to: query.compareTo)
        if isMainCut {
            query.compareTo = end(of: compare, asLongAs: main, calendar: calendar)
        } else {
            query.to = end(of: main, asLongAs: compare, calendar: calendar)
        }
        return query
    }
    
    private static func isRunning(from: String, to: String, today: Date, calendar: Calendar) -> Bool {
        let latest = calendar.dayString(from: today)
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: today) ?? today
        let isFinishedMonth = to == latest && from.hasSuffix("-01") && calendar.component(.day, from: tomorrow) == 1
        return from <= latest && to >= latest && !isFinishedMonth
    }
    
    private static func end(of period: (from: String, to: String), asLongAs cut: (from: String, to: String), calendar: Calendar) -> String {
        guard
            let from = calendar.date(fromDay: period.from),
            let start = calendar.date(fromDay: cut.from),
            let stop = calendar.date(fromDay: cut.to),
            let days = calendar.dateComponents([.day], from: start, to: stop).day,
            let end = calendar.date(byAdding: .day, value: days, to: from)
        else { return period.to }
        
        return min(period.to, calendar.dayString(from: end))
    }
    
    private static func preset(_ query: SearchQuery) -> SearchQuery {
        var query = query
        query.preset = switch (query.intent, query.group) {
        case (.compare, _): .thisMonth
        case (.find, _): .allTime
        case _ where query.sort != nil: .allTime
        case (.explain, _), (_, .month), (_, .week), (_, .weekday): .lastThreeMonths
        case (.total, .none), (.total, .category), (.total, .place), (.total, .day): .thisMonth
        }
        return query
    }
    
    private static func day(_ text: String, parser: AIValueParser, today: Date, calendar: Calendar) -> String {
        let start = calendar.startOfDay(for: today)
        guard
            let date = parser.day(from: text),
            let earliest = calendar.date(byAdding: .year, value: -yearsBack, to: start),
            let latest = calendar.date(byAdding: .year, value: yearsAhead, to: start),
            date >= earliest,
            date <= latest
        else { return "" }
        
        return calendar.dayString(from: date)
    }
}
