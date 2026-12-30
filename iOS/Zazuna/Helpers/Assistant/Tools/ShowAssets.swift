//
//  ShowAssets.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct ShowAssets: AssistantTool {
    private struct Journal {
        let shown: [AssetEntry]
        let year: [AssetEntry]
        let since: Date?
        let isYoung: Bool
        
        var hasIncome: Bool {
            year.contains { $0.kind == .income }
        }
        
        func year(of category: AssetEntryCategory) -> [AssetEntry] {
            year.filter { $0.category == category }
        }
    }
    
    private let itemLimit = 20
    private let historyLimit = 5
    private let source = "values are entered by the user"
    private let span = "journal in the period"
    
    func run(_ op: AssistantOp, maps: ContextMaps, snapshot: AssistantSnapshot) -> ToolOutput {
        let card = ShowTool.card(.assets, snapshot: snapshot)
        let year = AssetLedgerCalculator(calendar: snapshot.calendar).trailingYear(today: snapshot.today)
        guard let period = AskedPeriod(op, snapshot: snapshot, usual: year) else { return ShowTool.missing(card, op: op) }
        guard op.ref > 0 else { return list(in: period, card: card, op: op, snapshot: snapshot) }
        
        guard let asset = maps.assets[op.ref].flatMap({ id in snapshot.assets.first { $0.id == id } }) else { return ShowTool.missing(card, op: op) }
        return detail(of: asset, in: period, card: card, op: op, snapshot: snapshot)
    }
    
    // MARK: - List
    
    private func list(in period: AskedPeriod, card: ShowCard, op: AssistantOp, snapshot: AssistantSnapshot) -> ToolOutput {
        let currency = snapshot.currency
        let code = currency.baseCode
        let calculator = AssetCalculator()
        let summary = calculator.summary(of: snapshot.assets, convert: currency.conversion)
        let valued = calculator.values(of: snapshot.assets, convert: currency.conversion).map(\.asset)
        let isRising = op.sort == .smallest
        let ordered = (isRising ? valued.reversed() : valued) + calculator.sorted(snapshot.assets, convert: currency.conversion).dropFirst(valued.count)
        let entries = snapshot.assets.flatMap { snapshot.entries[$0.id] ?? [] }.filter { period.contains($0.day) }
        let ledger = AssetLedgerCalculator(calendar: snapshot.calendar).summary(of: entries, code: code, exchange: currency.exchange)
        let total = CardFigure(key: .value, value: AssistantResults.money(summary.amount, code: code))
        let missing = [
            count(.noValue, snapshot.assets.filter { $0.amount == nil }.count),
            count(.noRate, summary.excludedCount)
        ].compactMap(\.self)
        let journal = entries.isEmpty ? [] : figures(of: ledger, code: code)
        var card = card
        var section = ResultSection(opLine: "", rows: [], facts: [])
        
        card.query.sort = isRising ? op.sort : nil
        section.facts = [
            period.show([total] + missing + journal, items: ordered.map { .asset($0.id) }, first: entries.map(\.day).min(), limit: itemLimit, in: &card),
            ResultFact(label: "value of assets in total", value: total.value)
        ]
        section.facts += missing.map { ResultFact(label: "assets \(ShowTool.label(of: $0.key)), not in the total", value: $0.value) }
        section.facts += journal.map { ResultFact(label: "\(ShowTool.label(of: $0.key)) in total", value: $0.value) }
        section.facts += unrated(ledger, row: nil)
        
        for asset in ordered {
            guard let row = AssistantResults.add(row(of: asset), to: &section, merges: false) else { break }
            let journal = self.journal(of: asset, in: period, snapshot: snapshot)
            let figures = figures(of: asset, journal: journal, total: summary.amount, in: period, snapshot: snapshot)
            section.facts += facts(of: asset, figures: figures, journal: journal, row: row, in: period, snapshot: snapshot)
        }
        
        section.opLine = ShowTool.line(.assets, op: op, parts: ["rows by value, \(isRising ? "low to high" : "high to low")", source, span])
        return ShowTool.output(card, section: section, isEmpty: ordered.isEmpty)
    }
    
    // MARK: - One Asset
    
    private func detail(of asset: Asset, in period: AskedPeriod, card: ShowCard, op: AssistantOp, snapshot: AssistantSnapshot) -> ToolOutput {
        let currency = snapshot.currency
        let code = asset.currencyCode
        let ledger = AssetLedgerCalculator(calendar: snapshot.calendar)
        let journal = journal(of: asset, in: period, snapshot: snapshot)
        let total = AssetCalculator().summary(of: snapshot.assets, convert: currency.conversion).amount
        let summary = ledger.summary(of: journal.shown, code: code, exchange: currency.exchange)
        let figures = figures(of: asset, journal: journal, total: total, in: period, snapshot: snapshot)
        let shown = journal.shown.sorted { ($0.day, $0.createdAt) > ($1.day, $1.createdAt) }
        let expenses = ledger.expenses(of: shown, code: code, exchange: currency.exchange)
            .sorted { $0.amount == $1.amount ? $0.category.rawValue < $1.category.rawValue : $0.amount > $1.amount }
        var card = card
        var section = ResultSection(opLine: "", rows: [], facts: [])
        
        let row = AssistantResults.add(row(of: asset), to: &section)
        card.target = .asset(asset.id)
        section.facts = [period.show(
            figures + [count(.noRate, summary.excludedCount)].compactMap(\.self),
            items: shown.map { .ledgerEntry($0.id) },
            first: shown.last?.day,
            limit: historyLimit,
            in: &card
        )]
        section.facts += facts(of: asset, figures: figures, journal: journal, row: row, in: period, snapshot: snapshot)
        section.facts += expenses.map { ResultFact(row: row, label: "journal expense, \($0.category.rawValue)", value: AssistantResults.money($0.amount, code: code)) }
        section.facts += unrated(summary, row: row)
        section.facts += journal.isYoung ? [] : kept(journal, row: row, snapshot: snapshot)
        section.opLine = ShowTool.line(.assets, op: op, parts: (row.map { [AssistantResults.handle(of: $0)] } ?? []) + [source, span])
        return ShowTool.output(card, section: section)
    }
    
    // MARK: - Figures
    
    private func journal(of asset: Asset, in period: AskedPeriod, snapshot: AssistantSnapshot) -> Journal {
        let entries = snapshot.entries[asset.id] ?? []
        let since = entries.map(\.day).min()
        let year = AssetLedgerCalculator(calendar: snapshot.calendar).trailingYear(today: snapshot.today)
        
        return Journal(
            shown: entries.filter { period.contains($0.day) },
            year: entries.filter { entry in year.map { $0.start <= entry.day && entry.day < $0.end } ?? false },
            since: since,
            isYoung: since.flatMap { day in year.map { day > $0.start } } ?? false
        )
    }
    
    private func figures(of asset: Asset, journal: Journal, total: Decimal, in period: AskedPeriod, snapshot: AssistantSnapshot) -> [CardFigure] {
        let currency = snapshot.currency
        let code = asset.currencyCode
        let summary = AssetLedgerCalculator(calendar: snapshot.calendar).summary(of: journal.shown, code: code, exchange: currency.exchange)
        let value = asset.amount.map { CardFigure(key: .value, value: AssistantResults.money($0, code: code)) }
        let base = asset.amount.flatMap { currency.toBase($0, from: code) } ?? 0
        let share = snapshot.assets.count > 1 && base > 0 ? CardFigure(key: .share, value: .percent(base.percent(of: total))) : nil
        let isTold = period.isAsked || !journal.shown.isEmpty
        
        return [value, share].compactMap(\.self)
            + (isTold ? figures(of: summary, code: code) : [])
            + [trend(of: asset, journal: journal, snapshot: snapshot)].compactMap(\.self)
    }
    
    private func figures(of summary: LedgerSummary, code: String) -> [CardFigure] {
        [(CardFigureKey.income, summary.income), (.expense, summary.expense), (.net, summary.net)].map { key, amount in
            CardFigure(key: key, value: AssistantResults.money(amount, code: code))
        }
    }
    
    private func trend(of asset: Asset, journal: Journal, snapshot: AssistantSnapshot) -> CardFigure? {
        let trend = AssetLedgerCalculator(calendar: snapshot.calendar).trend(
            of: journal.year,
            value: asset.amount,
            code: asset.currencyCode,
            today: snapshot.today,
            exchange: snapshot.currency.exchange
        )
        let isDistorted = journal.isYoung || !journal.year(of: .sale).isEmpty || !journal.year(of: .purchases).isEmpty
        
        return switch trend {
        case .yield(_, let ratio, _): isDistorted ? nil : CardFigure(key: .yield, value: .percent(Int((ratio * 100).rounded())))
        case .ownership(let monthly, _): CardFigure(key: .ownCost, value: AssistantResults.money(monthly, code: asset.currencyCode))
        case nil: nil
        }
    }
    
    private func count(_ key: CardFigureKey, _ count: Int) -> CardFigure? {
        count > 0 ? CardFigure(key: key, value: .count(count)) : nil
    }
    
    // MARK: - Facts
    
    private func row(of asset: Asset) -> ResultRow {
        ResultRow(name: asset.name, codes: ["asset", asset.category.rawValue])
    }
    
    private func facts(of asset: Asset, figures: [CardFigure], journal: Journal, row: Int?, in period: AskedPeriod, snapshot: AssistantSnapshot) -> [ResultFact] {
        let currency = snapshot.currency
        let hides = !period.isAsked && !journal.hasIncome
        let isWorth = { (figure: CardFigure) in figure.key == .value || figure.key == .share }
        let told = figures.filter { !isWorth($0) && !(hides && ($0.key == .income || $0.key == .net)) }
        
        return (asset.amount == nil ? [ResultFact(row: row, label: "value", value: .text("not set"))] : [])
            + ShowTool.facts(of: figures.filter { isWorth($0) }, row: row, currency: currency)
            + (journal.hasIncome ? [] : [yes("no income recorded in the journal in the last year", row: row)])
            + ShowTool.facts(of: told, row: row, currency: currency)
            + year(of: asset, journal: journal, row: row, snapshot: snapshot)
    }
    
    private func year(of asset: Asset, journal: Journal, row: Int?, snapshot: AssistantSnapshot) -> [ResultFact] {
        let sums = [("sales", AssetEntryCategory.sale), ("purchases", .purchases)].compactMap { word, category -> ResultFact? in
            let entries = journal.year(of: category)
            guard !entries.isEmpty else { return nil }
            
            let summary = AssetLedgerCalculator(calendar: snapshot.calendar).summary(of: entries, code: asset.currencyCode, exchange: snapshot.currency.exchange)
            return ResultFact(row: row, label: "\(word) in the last year", value: AssistantResults.money(abs(summary.net), code: asset.currencyCode))
        }
        guard journal.isYoung else { return sums }
        return sums + [yes("the journal is younger than a year", row: row)] + kept(journal, row: row, snapshot: snapshot)
    }
    
    private func kept(_ journal: Journal, row: Int?, snapshot: AssistantSnapshot) -> [ResultFact] {
        journal.since.map { [ResultFact(row: row, label: "journal kept since", value: .day(snapshot.calendar.dayString(from: $0)))] } ?? []
    }
    
    private func unrated(_ summary: LedgerSummary, row: Int?) -> [ResultFact] {
        guard summary.excludedCount > 0 else { return [] }
        return [ResultFact(row: row, label: "journal entries without a rate, left out", value: .count(summary.excludedCount))]
    }
    
    private func yes(_ label: String, row: Int?) -> ResultFact {
        ResultFact(row: row, label: label, value: .text("yes"))
    }
}
