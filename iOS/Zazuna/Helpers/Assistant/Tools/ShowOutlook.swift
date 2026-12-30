//
//  ShowOutlook.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct ShowOutlook: AssistantTool {
    static let noRate = "no exchange rate"
    static let notComputed = "not computed yet"
    
    private let itemLimit = 20
    private let paymentLimit = 10
    private let largeLimit = 3
    
    static func balanceState(in snapshot: AssistantSnapshot) -> String {
        guard snapshot.isBalanceOn else { return "off" }
        guard !snapshot.balanceRecords.isEmpty else { return "not set up" }
        return snapshot.balance?.summary == nil ? notComputed : noRate
    }
    
    func run(_ op: AssistantOp, maps: ContextMaps, snapshot: AssistantSnapshot) -> ToolOutput {
        let calendar = snapshot.calendar
        let currency = snapshot.currency
        let parser = AIValueParser(calendar: calendar)
        let date = parser.day(from: op.date) ?? parser.day(from: op.to)
        let asked = parser.money(from: op.amount, currency: op.currency, fallback: snapshot.entryCode)
        let price = asked.flatMap { currency.toBase($0.amount, from: $0.code) }
        let balance = snapshot.baseBalance
        let outlook = OutlookCalculator(calendar: calendar).outlook(
            balance: balance,
            correctedOn: snapshot.balanceRecords.last?.day,
            payments: snapshot.payments,
            plans: snapshot.plans,
            received: snapshot.incomes,
            journal: snapshot.spends,
            today: snapshot.today,
            until: date,
            amount: price,
            baseCode: currency.baseCode,
            convert: currency.conversion
        )
        let figures = figures(of: outlook, balance: balance, asked: asked, isPriced: price != nil, snapshot: snapshot)
        let lines = FlowRows(snapshot: snapshot)
        let refs = lines.refs(charges: [], incomes: outlook.unmarked) + lines.refs(charges: outlook.payments, incomes: outlook.incomes)
        let unrated = asked.map { price == nil ? ["\(Self.noRate) for \($0.code)"] : [] } ?? []
        var card = ShowTool.card(.outlook, snapshot: snapshot)
        var section = ResultSection(
            opLine: ShowTool.line(.outlook, op: op, parts: ["payments and incomes until the day", "goal and debt payments are not counted"] + unrated),
            rows: [],
            facts: ShowTool.facts(of: figures, row: nil, currency: currency) + leftOut(of: outlook, snapshot: snapshot)
        )
        
        card.isBalanceOff = !snapshot.isBalanceOn
        card.query = ShowQuery(date: date.map { calendar.dayString(from: $0) } ?? "", amount: asked)
        card.figures = figures + [CardFigure(key: .count, value: .count(refs.count))]
        card.items = Array(refs.prefix(itemLimit))
        addRows(of: outlook, to: &section, snapshot: snapshot)
        return ShowTool.output(card, section: section, isEmpty: balance == nil && refs.isEmpty)
    }
    
    // MARK: - Facts
    
    private func figures(of outlook: Outlook, balance: Decimal?, asked: MoneyValue?, isPriced: Bool, snapshot: AssistantSnapshot) -> [CardFigure] {
        let calculator = OutlookCalculator(calendar: snapshot.calendar)
        let day = { (key: CardFigureKey, date: Date) in CardFigure(key: key, value: .day(snapshot.calendar.dayString(from: date))) }
        let money = { (key: CardFigureKey, amount: Decimal) in CardFigure(key: key, value: rounded(amount, snapshot: snapshot)) }
        let forecast = outlook.forecast
        let verdict = forecast?.verdict
        
        let coming = [
            day(.until, outlook.until),
            CardFigure(key: .days, value: .count(outlook.days)),
            balance.map { money(.balance, $0) } ?? CardFigure(key: .balanceState, value: .text(Self.balanceState(in: snapshot))),
            money(.payments, calculator.summary(of: outlook.payments).amount),
            money(.incomes, calculator.summary(of: outlook.incomes).amount)
        ]
        let path = [
            forecast.map { money(.lowest, $0.plain.lowest) },
            forecast.map { day(.lowestDay, $0.plain.lowestDay) },
            forecast?.usual.map { money(.usualLowest, $0.lowest) },
            forecast?.usual.map { day(.usualLowestDay, $0.lowestDay) },
            forecast.map { money(.onDay, $0.plain.end) },
            forecast.map { money(.perDay, $0.freePerDay) }
        ]
        let answer = [
            asked.map { CardFigure(key: .asked, value: .money($0)) },
            isPriced ? verdict.map { money(.afterAsked, $0.lowest) } : nil,
            verdict.map { CardFigure(key: isPriced ? .fit : .lasts, value: .text($0.fit.rawValue)) },
            verdict?.shortBy.map { money(.shortBy, $0) }
        ]
        return coming + (path + answer).compactMap(\.self)
    }
    
    private func leftOut(of outlook: Outlook, snapshot: AssistantSnapshot) -> [ResultFact] {
        let calculator = OutlookCalculator(calendar: snapshot.calendar)
        let unpriced = { (flows: [Outlook.Flow]) in flows.filter { $0.amount == nil }.count }
        let counts = [
            ("large purchases left out of the usual pace", outlook.pace?.large.count ?? 0),
            ("one-time expenses without a rate, left out of the usual pace", outlook.pace?.excludedCount ?? 0),
            ("payments without an amount, left out", unpriced(outlook.payments)),
            ("expected incomes without an amount, left out", unpriced(outlook.incomes + outlook.unmarked)),
            ("payments and incomes without a rate, left out", calculator.summary(of: outlook.payments + outlook.incomes + outlook.unmarked).excludedCount)
        ]
        let pace = outlook.pace.map { ResultFact(label: "usual one-time spending a day", value: rounded($0.perDay, snapshot: snapshot)) }
        return [pace].compactMap(\.self) + counts.filter { $0.1 > 0 }.map { ResultFact(label: $0.0, value: .count($0.1)) }
    }
    
    private func rounded(_ amount: Decimal, snapshot: AssistantSnapshot) -> FactValue {
        let code = snapshot.currency.baseCode
        return AssistantResults.money(amount.rounded(fractionDigits: CurrencyDigits.fractionDigits(of: code)), code: code)
    }
    
    // MARK: - Rows
    
    private func addRows(of outlook: Outlook, to section: inout ResultSection, snapshot: AssistantSnapshot) {
        let calendar = snapshot.calendar
        let currency = snapshot.currency
        let lines = FlowRows(snapshot: snapshot)
        let kinds = Dictionary(snapshot.payments.map { ($0.id, $0.kind) }) { first, _ in first }
        
        for flow in outlook.unmarked {
            guard let row = AssistantResults.add(ResultRow(name: flow.name, codes: ["regular income", "not marked received"]), to: &section, merges: false) else { return }
            section.facts.append(ResultFact(row: row, label: "expected on", value: .day(calendar.dayString(from: flow.date))))
            section.facts += flow.amount.map { AssistantResults.money($0, code: flow.currencyCode, label: "expected income not marked received", row: row, currency: currency) } ?? []
        }
        
        let payments = lines.entries(of: outlook.payments) { [KindCode(kinds[$0.itemID] ?? .subscription).rawValue] }.sorted { $0.total > $1.total }
        lines.add(payments.prefix(paymentLimit) + lines.entries(of: outlook.incomes, isIncome: true) { _ in ["regular income"] }, to: &section)
        
        for spend in outlook.pace?.large.sorted(by: { $0.day > $1.day }).prefix(largeLimit) ?? [] {
            let name = AssistantResults.row(ofRecord: spend.note, what: "one-time expense", category: spend.categoryID.flatMap { snapshot.categoryNames[$0] })
            guard let row = AssistantResults.add(name, to: &section, merges: false) else { return }
            section.facts.append(ResultFact(row: row, label: "day", value: .day(calendar.dayString(from: spend.day))))
            section.facts += AssistantResults.money(spend.amount, code: spend.currencyCode, label: "large purchase left out of the usual pace", row: row, currency: currency)
        }
    }
}
