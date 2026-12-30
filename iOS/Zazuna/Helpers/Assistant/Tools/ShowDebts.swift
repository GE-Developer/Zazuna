//
//  ShowDebts.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct ShowDebts: AssistantTool {
    private struct Side {
        let kind: DebtKind
        let debts: [Debt]
        let openCount: Int
        let left: CostSummary
        let need: Decimal?
    }
    
    private let itemLimit = 20
    private let historyLimit = 5
    
    func run(_ op: AssistantOp, maps: ContextMaps, snapshot: AssistantSnapshot) -> ToolOutput {
        guard op.ref > 0 else { return list(op: op, snapshot: snapshot) }
        
        let card = ShowTool.card(.debts, snapshot: snapshot)
        guard let debt = maps.debts[op.ref].flatMap({ id in snapshot.debts.first { $0.id == id } }) else { return ShowTool.missing(card, op: op) }
        return detail(of: debt, card: card, op: op, snapshot: snapshot)
    }
    
    // MARK: - Lists
    
    private func list(op: AssistantOp, snapshot: AssistantSnapshot) -> ToolOutput {
        let currency = snapshot.currency
        let asked = op.direction?.debtKind
        let sides = DebtKind.allCases.map { side(of: $0, snapshot: snapshot) }
        let shown = sides.filter { side in asked.map { side.kind == $0 } ?? !side.debts.isEmpty }
        let order = shown.count == 1 ? "rows as their screen orders them" : "rows: borrowed first, then lent; each as its screen orders them"
        let period = AskedPeriod(op, snapshot: snapshot)
        var cards: [ShowCard] = []
        var section = ResultSection(opLine: ShowTool.line(.debts, op: op, parts: [order + ": overdue first, then by due date"]), rows: [], facts: [])
        
        for side in shown {
            var card = card(of: side, snapshot: snapshot)
            if let period, !side.debts.isEmpty {
                let isFirst = cards.isEmpty
                let facts = show(period, of: side, in: &card, snapshot: snapshot)
                section.facts += isFirst ? facts : Array(facts.dropFirst())
            }
            cards.append(card)
        }
        section.facts += facts(of: shown.isEmpty ? sides : shown, code: currency.baseCode)
        
        for debt in shown.flatMap(\.debts) {
            guard let row = AssistantResults.add(resultRow(of: debt), to: &section, merges: false) else { break }
            let made = period.map { period in payments(of: debt, snapshot: snapshot).filter { period.contains($0.day) } } ?? []
            let figures = figures(of: debt, snapshot: snapshot) + (made.isEmpty ? [] : [repaid(by: made, code: debt.currencyCode)])
            section.facts += ShowTool.facts(of: figures, row: row, side: debt.kind, currency: currency)
        }
        
        let filled = cards.filter { !$0.items.isEmpty }
        let answers = filled.isEmpty ? cards : filled
        return ToolOutput(
            cards: (answers.isEmpty ? [emptyCard(snapshot: snapshot)] : answers).map { .show($0) },
            section: section,
            isEmpty: shown.allSatisfy { $0.debts.isEmpty }
        )
    }
    
    private func side(of kind: DebtKind, snapshot: AssistantSnapshot) -> Side {
        let convert = snapshot.currency.conversion
        let calculator = DebtCalculator(calendar: snapshot.calendar)
        let open = snapshot.openDebts(of: kind).map { (debt: $0, repaid: repaid(of: $0, snapshot: snapshot)) }
        let totals = DebtTotals()
        
        return Side(
            kind: kind,
            debts: snapshot.screenDebts.filter { $0.kind == kind },
            openCount: open.count,
            left: totals.left(open.map { (debt: $0.debt, left: calculator.left(of: $0.debt, repaid: $0.repaid)) }, convert: convert),
            need: totals.needPerMonth(open.map { (debt: $0.debt, need: need(of: $0.debt, repaid: $0.repaid, snapshot: snapshot)) }, convert: convert)
        )
    }
    
    private func facts(of sides: [Side], code: String) -> [ResultFact] {
        let owed = sides.map { side in
            ResultFact(label: side.kind == .borrowed ? "owed by the user in total" : "owed to the user in total", value: AssistantResults.money(side.left.amount, code: code))
        }
        let needs = sides.compactMap { side in
            side.need.map { ResultFact(label: "need a month in total, debts the user owes", value: AssistantResults.money($0, code: code)) }
        }
        let active = sides.map { ResultFact(label: "active \($0.kind.rawValue) debts", value: .count($0.openCount)) }
        let excluded = sides.filter { $0.left.excludedCount > 0 }.map { side in
            ResultFact(label: "debts without a rate, left out of the total \(side.kind == .borrowed ? "the user owes" : "owed to the user")", value: .count(side.left.excludedCount))
        }
        return owed + needs + active + excluded
    }
    
    private func card(of side: Side, snapshot: AssistantSnapshot) -> ShowCard {
        let money = { (amount: Decimal) in AssistantResults.money(amount, code: snapshot.currency.baseCode) }
        var card = ShowTool.card(.debts, snapshot: snapshot)
        card.query.debtKind = side.kind
        card.figures = [
            CardFigure(key: .left, value: money(side.left.amount)),
            side.need.map { CardFigure(key: .needPerMonth, value: money($0)) },
            CardFigure(key: .count, value: .count(side.openCount)),
            side.left.excludedCount > 0 ? CardFigure(key: .noRate, value: .count(side.left.excludedCount)) : nil
        ].compactMap(\.self)
        card.items = side.debts.prefix(itemLimit).map { .debt($0.id) }
        return card
    }
    
    private func emptyCard(snapshot: AssistantSnapshot) -> ShowCard {
        var card = ShowTool.card(.debts, snapshot: snapshot)
        card.figures = [CardFigure(key: .count, value: .count(0))]
        return card
    }
    
    // MARK: - One Debt
    
    private func detail(of debt: Debt, card: ShowCard, op: AssistantOp, snapshot: AssistantSnapshot) -> ToolOutput {
        let calendar = snapshot.calendar
        let payments = latest(payments(of: debt, snapshot: snapshot))
        let repaidOn = DebtCalculator(calendar: calendar).repaidDay(of: debt, payments: payments).map { CardFigure(key: .repaidOn, value: .day(calendar.dayString(from: $0))) }
        let pace = pace(of: debt, op: op, snapshot: snapshot)
        var card = card
        var section = ResultSection(opLine: "", rows: [], facts: [])
        
        let row = AssistantResults.add(resultRow(of: debt), to: &section)
        card.target = .debt(debt.id)
        card.figures = figures(of: debt, snapshot: snapshot) + [repaidOn].compactMap(\.self)
        card.items = payments.prefix(historyLimit).map { .repayment($0.id) }
        
        section.facts = ShowTool.facts(of: card.figures, row: row, side: debt.kind, currency: snapshot.currency)
        section.facts += facts(of: pace, debt: debt, payments: payments, row: row, snapshot: snapshot)
        if let period = AskedPeriod(op, snapshot: snapshot) {
            let shown = payments.filter { period.contains($0.day) }
            let figure = repaid(by: shown, code: debt.currencyCode)
            section.facts.append(period.show([figure], items: shown.map { .repayment($0.id) }, first: shown.last?.day, limit: itemLimit, in: &card))
            section.facts += ShowTool.facts(of: [figure], row: row, currency: snapshot.currency)
        }
        section.opLine = ShowTool.line(.debts, op: op, parts: (row.map { [AssistantResults.handle(of: $0)] } ?? []) + pace.notes)
        pace.show(in: &card)
        return ShowTool.output(card, section: section)
    }
    
    private func pace(of debt: Debt, op: AssistantOp, snapshot: AssistantSnapshot) -> AskedPace {
        let left = DebtCalculator(calendar: snapshot.calendar).left(of: debt, repaid: repaid(of: debt, snapshot: snapshot))
        return AskedPace(op, left: left, code: debt.currencyCode, takesDate: debt.kind == .borrowed, snapshot: snapshot)
    }
    
    private func facts(of pace: AskedPace, debt: Debt, payments: [DebtPayment], row: Int?, snapshot: AssistantSnapshot) -> [ResultFact] {
        let asked = ShowTool.facts(of: pace.figures, row: row, currency: snapshot.currency)
        guard debt.kind == .borrowed else { return asked }
        
        let lately = DebtCalculator(calendar: snapshot.calendar).monthlyRepayments(payments, today: snapshot.today)
        let facts = asked + pace.facts(lately: lately, label: "repaid a month lately", row: row)
        return facts.isEmpty ? [] : facts + [ResultFact(row: row, label: "interest", value: .text("not counted"))]
    }
    
    // MARK: - Period
    
    private func show(_ period: AskedPeriod, of side: Side, in card: inout ShowCard, snapshot: AssistantSnapshot) -> [ResultFact] {
        let currency = snapshot.currency
        let shown = latest(side.debts.flatMap { payments(of: $0, snapshot: snapshot) }).filter { period.contains($0.day) }
        let repaid = shown.reduce(into: CostSummary()) { $0.add(converted: currency.toBase($1.amount, from: $1.currencyCode)) }
        let total = AssistantResults.money(repaid.amount, code: currency.baseCode)
        let excluded = repaid.excludedCount > 0 ? CardFigure(key: .noRate, value: .count(repaid.excludedCount)) : nil
        let figures = [CardFigure(key: .paidBack, value: total), excluded].compactMap(\.self)
        let fact = period.show(figures, items: shown.map { .repayment($0.id) }, first: shown.last?.day, limit: itemLimit, in: &card)
        return [fact, ResultFact(label: "repaid \(side.kind == .borrowed ? "by" : "to") the user in the period", value: total)]
    }
    
    private func repaid(by payments: [DebtPayment], code: String) -> CardFigure {
        CardFigure(key: .paidBack, value: AssistantResults.money(DebtCalculator().repaid(by: payments), code: code))
    }
    
    // MARK: - Facts
    
    private func resultRow(of debt: Debt) -> ResultRow {
        ResultRow(name: debt.name, codes: ["debt", debt.kind.rawValue, debt.category.rawValue])
    }
    
    private func figures(of debt: Debt, snapshot: AssistantSnapshot) -> [CardFigure] {
        let calendar = snapshot.calendar
        let calculator = DebtCalculator(calendar: calendar)
        let code = debt.currencyCode
        let repaid = repaid(of: debt, snapshot: snapshot)
        let status = calculator.status(of: debt, repaid: repaid, today: snapshot.today)
        
        return [
            CardFigure(key: .status, value: .text(AssistantContext.code(of: status))),
            CardFigure(key: .left, value: AssistantResults.money(calculator.left(of: debt, repaid: repaid), code: code)),
            CardFigure(key: .amount, value: AssistantResults.money(debt.amount, code: code)),
            CardFigure(key: .repaid, value: AssistantResults.money(repaid, code: code)),
            need(of: debt, repaid: repaid, snapshot: snapshot).map { CardFigure(key: .needPerMonth, value: AssistantResults.money($0, code: code)) },
            debt.dueDate.map { CardFigure(key: .dueDate, value: .day(calendar.dayString(from: $0))) }
        ].compactMap(\.self)
    }
    
    private func need(of debt: Debt, repaid: Decimal, snapshot: AssistantSnapshot) -> Decimal? {
        let calculator = DebtCalculator(calendar: snapshot.calendar)
        guard calculator.status(of: debt, repaid: repaid, today: snapshot.today) == .repaying else { return nil }
        return calculator.monthlyNeed(of: debt, repaid: repaid, today: snapshot.today)
    }
    
    private func repaid(of debt: Debt, snapshot: AssistantSnapshot) -> Decimal {
        DebtCalculator(calendar: snapshot.calendar).repaid(by: payments(of: debt, snapshot: snapshot))
    }
    
    private func payments(of debt: Debt, snapshot: AssistantSnapshot) -> [DebtPayment] {
        snapshot.debtPayments[debt.id] ?? []
    }
    
    private func latest(_ payments: [DebtPayment]) -> [DebtPayment] {
        payments.sorted { ($0.day, $0.createdAt) > ($1.day, $1.createdAt) }
    }
}
