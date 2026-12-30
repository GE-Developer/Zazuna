//
//  SearchSectionBuilder.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct SearchSectionBuilder {
    private var section = ResultSection(opLine: "", rows: [], facts: [])
    
    private var main: SearchPeriod {
        result.main
    }
    
    private var isIncome: Bool {
        main.isIncome(for: query.kinds)
    }
    
    private var compared: [SearchRecord] {
        result.compare?.side(income: isIncome) ?? []
    }
    
    private var isOpen: Bool {
        main.from <= engine.beginning
    }
    
    private var start: Date? {
        isOpen ? main.records.last?.day : main.from
    }
    
    private var side: [CategoryKind] {
        isIncome ? [.income] : [.spending, .subscription, .expense]
    }
    
    private var found: [SearchRecord] {
        query.isRanking && !query.ranksAmounts && query.sort != .frequent ? main.records : main.side
    }
    
    private var entries: [SearchEntry] {
        query.page(of: result.entries, upTo: query.limit > 0 ? mostRecords : shownRecords)
    }
    
    private var shownTotal: Decimal {
        let entries = query.sort == .frequent ? query.page(of: result.groups, upTo: mostRecords).map(\.total) : entries.map { $0.record.base ?? 0 }
        return entries.reduce(0, +)
    }
    
    private var kinds: String {
        if query.sort == .frequent { return AssistantResults.kinds(isIncome ? [.income] : [.spending]) }
        guard query.kinds.isEmpty else { return AssistantResults.kinds(query.kinds) }
        return AssistantResults.kinds(found.count > main.side.count ? side + [.income] : side)
    }
    
    private var groupLimit: Int {
        switch query.group {
        case .month: 24
        case .week: 26
        case .day: 31
        case .weekday: 7
        case .none, .category, .place: 12
        }
    }
    
    private var groupOrder: String {
        let isDated = [.month, .week, .day].contains(query.group)
        return switch query.sort {
        case .smallest?: "rows by total, low to high"
        case .frequent?: "rows by number of records, most first"
        case .oldest? where isDated: "oldest first"
        case .newest? where isDated, nil where isDated: "newest first"
        case nil where query.group == .weekday: "in the order of the week"
        case .largest?, .newest?, .oldest?, nil: "rows by total, high to low"
        }
    }
    
    private var code: String {
        snapshot.currency.baseCode
    }
    
    private var calendar: Calendar {
        snapshot.calendar
    }
    
    private let query: SearchQuery
    private let result: SearchResult
    private let snapshot: AssistantSnapshot
    private let engine: SearchEngine
    private let data: SearchData
    private let shownRecords = 10
    private let mostRecords = 20
    private let topLimit = 5
    private let roomyGroups = 12
    private let longDays = 45
    private let monthDays = Decimal(string: "30.4375") ?? 30
    
    init(query: SearchQuery, result: SearchResult, snapshot: AssistantSnapshot, engine: SearchEngine, data: SearchData) {
        self.query = query
        self.result = result
        self.snapshot = snapshot
        self.engine = engine
        self.data = data
    }
    
    mutating func build() -> ResultSection {
        var parts = ["search \(query.intent.rawValue): \(kinds)"] + filters() + (isOpen ? ["all time"] : [])
        
        addPeriod()
        parts += addTotals()
        addLimits()
        
        if main.records.isEmpty, compared.isEmpty {
            parts.append("nothing found")
        } else if query.isRanking {
            parts += addRanking()
        } else {
            parts += addGroups() + addTops()
            parts += query.intent == .find || query.intent == .explain ? addRecords() : []
        }
        
        section.opLine = parts.joined(separator: "; ")
        return section
    }
    
    // MARK: - Filters
    
    private mutating func filters() -> [String] {
        let categories = query.categoryIDs.compactMap { id in
            categoryRow(id).flatMap { AssistantResults.add($0, to: &section) }
        }
        let payments = query.paymentIDs.compactMap { id in snapshot.payments.first { $0.id == id } }.compactMap { payment in
            AssistantResults.add(ResultRow(name: payment.name, codes: [KindCode(payment.kind).rawValue]), to: &section)
        }
        let words = query.words.compactMap { word in
            AssistantResults.add(ResultRow(name: word, codes: ["words"]), to: &section)
        }
        
        let named = [(name: "categories", rows: categories), (name: "payments", rows: payments), (name: "words", rows: words)]
            .filter { !$0.rows.isEmpty }
            .map { "\($0.name) " + AssistantResults.handles(of: $0.rows) }
        return query.except && !named.isEmpty ? ["everything except " + named.joined(separator: ", ")] : named
    }
    
    // MARK: - Totals
    
    private mutating func addPeriod() {
        if let start {
            add("period", .period(from: calendar.dayString(from: start), to: calendar.dayString(from: main.to)))
        }
        if let compare = result.compare {
            add("compared with", .period(from: calendar.dayString(from: compare.from), to: calendar.dayString(from: compare.to)))
        }
    }
    
    private mutating func addTotals() -> [String] {
        let total = main.total(income: isIncome)
        let month = SearchTool.totalMonth(of: query, today: snapshot.today, calendar: calendar)
        guard !main.records.isEmpty || !compared.isEmpty || month != nil else { return [] }
        
        if query.isRanking {
            if query.limit > 0 || query.skip > 0 {
                add("total of the shown records", money(shownTotal))
            }
            add("total of all matching records", money(total))
        } else {
            add("total", money(total))
        }
        addComparison(of: total)
        if let month {
            addUsual(of: total, month: month)
        }
        guard !main.records.isEmpty else { return [] }
        
        let missing = found.filter { $0.base == nil }.count
        let days = start.map { (calendar.dateComponents([.day], from: $0, to: main.to).day ?? 0) + 1 } ?? 0
        add("records found", .count(found.count))
        add("days in the period", .count(days))
        if !query.isRanking {
            addAverages(of: total, days: days, priced: found.count - missing)
            addShare(of: total)
        }
        if !main.isIncomeOnly, main.earned > 0, query.sort != .frequent, !query.ranksAmounts {
            add("income in the period", money(main.earned))
        }
        if missing > 0 {
            add("records without a rate", .count(missing))
        }
        return addConverted(total)
    }
    
    private mutating func addComparison(of total: Decimal) {
        guard let earlier = result.compare?.total(income: isIncome) else { return }
        
        let difference = total - earlier
        let missing = compared.filter { $0.base == nil }.count
        add("compared total", money(earlier))
        if difference != 0 {
            add(difference > 0 ? "total above compared by" : "total below compared by", money(abs(difference)))
        }
        if earlier > 0, !main.records.isEmpty {
            add("total against compared, times", .ratio((total / earlier).rounded(fractionDigits: 2)))
        }
        if missing > 0 {
            add("records without a rate in the compared period", .count(missing))
        }
    }
    
    private mutating func addUsual(of total: Decimal, month: Date) {
        let today = calendar.startOfDay(for: snapshot.today)
        let last = calendar.date(byAdding: DateComponents(month: 1, day: -1), to: month) ?? main.to
        let stop = min(main.to, today)
        let whole = UsualSpending.spans(from: month, to: last, calendar: calendar)
        let same = UsualSpending.spans(from: month, to: stop, calendar: calendar)
        guard let first = whole.first, let previous = whole.last else { return }
        
        let everything = search(SearchQuery(from: calendar.dayString(from: first.from), to: calendar.dayString(from: previous.to))).main.records
        let matching = search(edited {
            $0.preset = nil
            $0.from = calendar.dayString(from: first.from)
            $0.to = calendar.dayString(from: previous.to)
            $0.group = .none
        }).main.records
        let months = UsualSpending.months(of: month, in: whole.map { (start: $0.from, outgoing: sum(of: everything, in: $0)) }, calendar: calendar)
        guard !months.isEmpty else { return }
        
        let isThisMonth = last >= today
        let names = AssistantResults.names(ofMonths: months, calendar: calendar)
        let usual = rounded(same.filter { months.contains($0.from) }.map { sum(of: matching, in: $0) }.average)
        let isWhole = stop == last
        let isPreviousAlone = isWhole && months == [previous.from]
        
        if months.contains(previous.from) {
            let name = AssistantResults.names(ofMonths: [previous.from], calendar: calendar)
            add(isThisMonth ? "total of the whole last month" : "total in \(name), the month before", money(sum(of: matching, in: previous)))
        }
        if !isPreviousAlone {
            let label = isWhole ? "month total" : "total by this day of the month"
            add(months.count > 1 ? "usual \(label), average of \(names)" : "\(label) in \(names)", money(usual))
        }
        if total != usual {
            let base = months.count > 1 ? "the usual" : (isWhole ? names : "the same days of \(names)")
            add("total \(total > usual ? "above" : "below") \(base) by", money(abs(total - usual)))
        }
    }
    
    private mutating func addAverages(of total: Decimal, days: Int, priced: Int) {
        if days > longDays, let start {
            let known = search(SearchQuery(from: calendar.dayString(from: start), to: calendar.dayString(from: main.to))).main.records.last?.day ?? start
            let first = max(start, calendar.monthStart(of: known))
            let label = first > start ? "average a month since the first record" : "average a month"
            add(label, money(rounded(total / months(from: first, to: main.to))))
        }
        if priced > 0 {
            add("average a record", money(rounded(total / Decimal(priced))))
        }
    }
    
    private func months(from start: Date, to end: Date) -> Decimal {
        let after = calendar.date(byAdding: .day, value: 1, to: end) ?? end
        guard start != calendar.monthStart(of: start) || after != calendar.monthStart(of: after) else {
            return Decimal(max(calendar.monthNumber(of: after) - calendar.monthNumber(of: start), 1))
        }
        return max(Decimal(calendar.dateComponents([.day], from: start, to: after).day ?? 0) / monthDays, 1)
    }
    
    private mutating func addShare(of total: Decimal) {
        guard query.hasSubject || query.hasLimits || (!query.kinds.isEmpty && !Set(side).isSubset(of: query.kinds)) else { return }
        
        let whole = search(SearchQuery(from: calendar.dayString(from: main.from), to: calendar.dayString(from: main.to))).main.total(income: isIncome)
        guard whole > 0 else { return }
        add("share of all \(isIncome ? "income" : "spending") in the period", .percent(total.percent(of: whole)))
    }
    
    private mutating func addConverted(_ total: Decimal) -> [String] {
        let target = query.toCurrency
        let codes = [target, query.currency].filter { !$0.isEmpty && $0 != code }
        if !target.isEmpty, target != code, let amount = snapshot.currency.convert(total, from: code, to: target) {
            add((query.isRanking ? "total of all matching records" : "total") + " in \(target)", AssistantResults.money(rounded(amount, in: target), code: target))
        }
        return Set(codes).filter { snapshot.currency.convert(1, from: code, to: $0) == nil }.sorted().map { "no exchange rate for \($0)" }
    }
    
    private mutating func addLimits() {
        let limits = query.currency.nonEmpty ?? code
        if let minimum = query.minAmount {
            add("minimum amount", AssistantResults.money(minimum, code: limits))
        }
        if let maximum = query.maxAmount {
            add("maximum amount", AssistantResults.money(maximum, code: limits))
        }
    }
    
    // MARK: - Ranking
    
    private mutating func addRanking() -> [String] {
        let order = switch query.sort {
        case .newest?, nil: "records by day, newest first"
        case .oldest?: "records by day, oldest first"
        case .largest?: "entries by amount, largest first"
        case .smallest?: "entries by amount, smallest first"
        case .frequent?: "places by number of records, most first"
        }
        let rows = query.sort == .frequent ? addPlaces() : addEntries()
        let count = rows.count == 1 ? AssistantResults.handles(of: rows) : "\(rows.count)"
        let skipped = query.skip > 0 ? ["\(query.skip) skipped"] : []
        
        return [order] + skipped + [rows.isEmpty ? "nothing left to show" : "\(count) shown"]
    }
    
    private mutating func addPlaces() -> [Int] {
        let places = query.page(of: result.groups, upTo: query.limit > 0 ? mostRecords : shownRecords)
        return addTotals(of: places, by: .place)
    }
    
    private mutating func addEntries() -> [Int] {
        var rows: [String: Int] = [:]
        let shown = entries.compactMap { entry -> Int? in
            guard let row = addEntry(entry) else { return nil }
            rows[entry.id] = row
            return row
        }
        
        if query.ranksAmounts, query.skip == 0 {
            addLeaders(rows: rows)
        }
        return shown
    }
    
    private mutating func addEntry(_ entry: SearchEntry) -> Int? {
        let record = entry.record
        let isPayment = query.ranksAmounts && record.chargeDay != nil
        guard let row = AssistantResults.add(self.row(of: record), to: &section, merges: false) else { return nil }
        
        add(isPayment ? "amount, one charge" : "amount", amount(of: record), row: row)
        addShown(record, row: row)
        add("day", day(record.day), row: row)
        if isPayment {
            addCharges(of: entry, row: row)
        }
        return row
    }
    
    private mutating func addLeaders(rows: [String: Int]) {
        let priced = result.entries.filter { $0.record.base != nil }
        guard
            let once = priced.first(where: { $0.record.chargeDay == nil }),
            let regular = priced.first(where: { $0.record.chargeDay != nil })
        else { return }
        
        let word = query.sort == .largest ? "biggest" : "smallest"
        if let row = rows[once.id] ?? AssistantResults.add(row(of: once.record), to: &section, merges: false) {
            add("\(word) one-time expense", amount(of: once.record), row: row)
            if rows[once.id] == nil {
                add("day", day(once.record.day), row: row)
            }
        }
        if let row = rows[regular.id] ?? AssistantResults.add(row(of: regular.record), to: &section, merges: false) {
            add("\(word) regular payment, one charge", amount(of: regular.record), row: row)
            if rows[regular.id] == nil {
                addCharges(of: regular, row: row)
            }
        }
    }
    
    private mutating func addCharges(of entry: SearchEntry, row: Int) {
        add("times", .count(entry.times), row: row)
        add("total", money(entry.total), row: row)
    }
    
    // MARK: - Groups
    
    private mutating func addGroups() -> [String] {
        let shown = query.page(of: result.groups, upTo: groupLimit)
        guard query.group != .none, !shown.isEmpty else { return [] }
        
        let rest = result.groups.count - shown.count
        defer {
            if rest > 0 {
                add("other groups total", money(result.groups.reduce(0) { $0 + $1.total } - shown.reduce(0) { $0 + $1.total }))
            }
        }
        
        let head = "grouped by \(query.group.rawValue), "
        switch query.group {
        case .none:
            return []
        case .category:
            let named = addTotals(of: shown, by: .category)
            return named.isEmpty ? [] : [ordered(head + groupOrder, of: shown)]
        case .place:
            addTotals(of: shown, by: .place)
            return [head + groupOrder]
        case .month, .week, .day, .weekday:
            let rows = shown.compactMap { group in addDated(group).map { (row: $0, amount: group.total) } }
            return [[head + groupOrder, AssistantResults.extremes(of: rows)].compactMap(\.self).joined(separator: "; ")]
        }
    }
    
    private mutating func addDated(_ group: SearchGroup) -> Int? {
        guard let label = label(of: group) else { return nil }
        guard let row = AssistantResults.add(ResultRow(name: label.name, codes: [query.group.rawValue]), to: &section) else { return nil }
        
        add(query.group.rawValue, label.value, row: row)
        add("total", money(group.total), row: row)
        return row
    }
    
    private func label(of group: SearchGroup) -> (name: String, value: FactValue)? {
        guard let start = group.start else {
            return Int(group.id).map { number in
                (name: weekday(number, locale: .posix), value: .text(weekday(number, locale: snapshot.locale)))
            }
        }
        
        let day = calendar.dayString(from: start)
        switch query.group {
        case .month:
            let month = calendar.monthString(from: start)
            return (name: month, value: .month(month))
        case .week:
            let end = calendar.date(byAdding: .day, value: 6, to: start) ?? start
            return (name: day, value: .period(from: day, to: calendar.dayString(from: end)))
        case .none, .category, .place, .day, .weekday:
            return (name: day, value: .day(day))
        }
    }
    
    private func weekday(_ number: Int, locale: Locale) -> String {
        var calendar = calendar
        calendar.locale = locale
        return calendar.standaloneWeekdaySymbols[number - 1]
    }
    
    // MARK: - Categories and places
    
    private mutating func addTops() -> [String] {
        guard result.groups.count <= roomyGroups || [.category, .place].contains(query.group) else { return [] }
        
        let order = result.compare == nil ? "by total, high to low" : "by change, largest first"
        let categories = query.group == .category || (!query.categoryIDs.isEmpty && !query.except) ? [] : tops(by: .category)
        let places = query.group == .place ? [] : tops(by: .place)
        let named = addTotals(of: categories, by: .category)
        addTotals(of: places, by: .place)
        
        return [
            named.isEmpty ? nil : ordered("categories \(order)", of: categories),
            places.isEmpty ? nil : "places \(order)"
        ].compactMap(\.self)
    }
    
    private func tops(by grouping: SearchGrouping) -> [SearchGroup] {
        let groups = search(edited { $0.group = grouping }).groups
        return Array(groups.sorted { first, second in
            (abs(first.change ?? 0), first.total, second.id) > (abs(second.change ?? 0), second.total, first.id)
        }.prefix(topLimit))
    }
    
    private func ordered(_ text: String, of groups: [SearchGroup]) -> String {
        let isNamelessFirst = groups.first.map { $0.categoryID.flatMap { categoryRow($0) } == nil } ?? false
        return text + (isNamelessFirst ? ", records without a category come first" : "")
    }
    
    @discardableResult
    private mutating func addTotals(of groups: [SearchGroup], by grouping: SearchGrouping) -> [Int] {
        groups.compactMap { group in
            let named = grouping == .place ? group.name.map { ResultRow(name: $0, codes: ["place"]) } : group.categoryID.flatMap { categoryRow($0) }
            let row = named.flatMap { AssistantResults.add($0, to: &section) }
            guard row != nil || named == nil else { return nil }
            
            let label = row == nil ? "without a \(grouping.rawValue), " : ""
            add(label + "total", money(group.total), row: row)
            if grouping == .place, group.compareTotal == nil {
                add(label + "times", .count(group.count), row: row)
            }
            if let earlier = group.compareTotal {
                add(label + "compared total", money(earlier), row: row)
            }
            if let change = group.change, change != 0 {
                add(label + (change > 0 ? "above compared by" : "below compared by"), money(abs(change)), row: row)
            }
            return row
        }
    }
    
    // MARK: - Records
    
    private mutating func addRecords() -> [String] {
        let rows = main.records.prefix(shownRecords).compactMap { record -> (row: Int, base: Decimal?)? in
            guard let row = AssistantResults.add(row(of: record), to: &section, merges: false) else { return nil }
            
            add("amount", amount(of: record), row: row)
            addShown(record, row: row)
            add("day", day(record.day), row: row)
            return (row: row, base: record.base)
        }
        let priced = rows.compactMap { item in item.base.map { (row: item.row, amount: $0) } }
        
        return rows.isEmpty ? [] : [["records by day, newest first", AssistantResults.extremes(of: priced)].compactMap(\.self).joined(separator: "; ")]
    }
    
    private mutating func addShown(_ record: SearchRecord, row: Int) {
        guard let target = [query.toCurrency, query.currency].first(where: { !$0.isEmpty }), target != code else { return }
        
        let amount = record.code == target ? record.amount : record.base.flatMap { snapshot.currency.convert($0, from: code, to: target) }
        if let amount {
            add("amount in \(target)", AssistantResults.money(rounded(amount, in: target), code: target), row: row)
        }
    }
    
    private func row(of record: SearchRecord) -> ResultRow {
        let isRanked = query.ranksAmounts && record.chargeDay != nil
        let what = switch record.kind {
        case .income: "income"
        case .spending: "one-time expense"
        case .subscription, .expense: isRanked ? KindCode(record.kind).rawValue : "charge"
        }
        return AssistantResults.row(ofRecord: record.name, what: what, category: record.categoryID.flatMap { snapshot.categoryNames[$0] })
    }
    
    // MARK: - Helpers
    
    private func search(_ query: SearchQuery) -> SearchResult {
        engine.run(query, data: data)
    }
    
    private mutating func add(_ label: String, _ value: FactValue, row: Int? = nil) {
        section.facts.append(ResultFact(row: row, label: label, value: value))
    }
    
    private func categoryRow(_ id: UUID) -> ResultRow? {
        guard let category = snapshot.categories.first(where: { $0.id == id }), let name = snapshot.categoryNames[id]?.nonEmpty else { return nil }
        return ResultRow(name: name, codes: ["category", KindCode(category.kind).word])
    }
    
    private func amount(of record: SearchRecord) -> FactValue {
        record.base.map { money($0) } ?? AssistantResults.money(record.amount, code: record.code)
    }
    
    private func day(_ day: Date) -> FactValue {
        .day(calendar.dayString(from: day))
    }
    
    private func money(_ amount: Decimal) -> FactValue {
        AssistantResults.money(amount, code: code)
    }
    
    private func rounded(_ amount: Decimal, in target: String? = nil) -> Decimal {
        amount.rounded(fractionDigits: CurrencyDigits.fractionDigits(of: target ?? code))
    }
    
    private func sum(of records: [SearchRecord], in span: UsualSpending.Span) -> Decimal {
        records.filter { ($0.kind == .income) == isIncome && $0.day >= span.from && $0.day <= span.to }.reduce(0) { $0 + ($1.base ?? 0) }
    }
    
    private func edited(_ change: (inout SearchQuery) -> Void) -> SearchQuery {
        var query = query
        change(&query)
        return query
    }
}
