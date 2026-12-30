//
//  ShowUpcoming.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct ShowUpcoming: AssistantTool {
    private struct Span {
        let start: Date
        let days: Int
        let query: ShowQuery
    }
    
    private let defaultDays = 7
    private let maxDays = 366
    private let itemLimit = 20
    
    func run(_ op: AssistantOp, maps: ContextMaps, snapshot: AssistantSnapshot) -> ToolOutput {
        let calendar = snapshot.calendar
        let currency = snapshot.currency
        let calculator = OutlookCalculator(calendar: calendar)
        let today = calendar.startOfDay(for: snapshot.today)
        let span = span(of: op, today: today, calendar: calendar)
        let end = calendar.date(byAdding: .day, value: span.days, to: span.start) ?? span.start
        let last = calendar.date(byAdding: .day, value: -1, to: end) ?? span.start
        let charges = calculator.charges(of: snapshot.payments, from: span.start, until: end, convert: currency.conversion)
        let incomes = calculator.incomes(of: snapshot.plans, received: snapshot.incomes, from: span.start, until: end, convert: currency.conversion)
        let payments = Dictionary(snapshot.payments.map { ($0.id, $0) }) { first, _ in first }
        let isPaid = { (flow: Outlook.Flow) in payments[flow.itemID]?.paidAmount(on: flow.date, calendar: calendar) != nil }
        let unpaid = charges.filter { !isPaid($0) }
        let left = calculator.summary(of: unpaid)
        let expected = calculator.summary(of: incomes)
        let excluded = left.excludedCount + expected.excludedCount
        let unpriced = unpaid.filter { $0.amount == nil }.count
        let money = { (amount: Decimal) in AssistantResults.money(amount, code: currency.baseCode) }
        var card = ShowTool.card(.upcoming, snapshot: snapshot)
        var section = ResultSection(opLine: "", rows: [], facts: [
            ResultFact(label: span.start == today ? "days ahead" : "days in the period", value: .count(span.days)),
            ResultFact(label: "period", value: .period(from: calendar.dayString(from: span.start), to: calendar.dayString(from: last))),
            ResultFact(label: "unpaid payments in total", value: money(left.amount)),
            ResultFact(label: "expected incomes in total", value: money(expected.amount)),
            unpriced > 0 ? ResultFact(label: "unpaid payments without an amount, left out of the total", value: .count(unpriced)) : nil,
            excluded > 0 ? ResultFact(label: "items without a rate", value: .count(excluded)) : nil
        ].compactMap(\.self))
        
        card.query = span.query
        card.figures = [
            CardFigure(key: .total, value: money(left.amount)),
            CardFigure(key: .income, value: money(expected.amount)),
            CardFigure(key: .count, value: .count(charges.count + incomes.count)),
            excluded > 0 ? CardFigure(key: .noRate, value: .count(excluded)) : nil
        ].compactMap(\.self)
        
        let lines = FlowRows(snapshot: snapshot)
        card.items = Array(lines.refs(charges: charges, incomes: incomes).prefix(itemLimit))
        let dues = lines.entries(of: charges) { flow in
            [KindCode(payments[flow.itemID]?.kind ?? .subscription).rawValue, isPaid(flow) ? "paid" : "unpaid"]
        }
        let rows = lines.add(dues + lines.entries(of: incomes, isIncome: true) { _ in ["regular income"] }, to: &section)
        let parts = ["payments and incomes by day, soonest first", AssistantResults.extremes(of: rows)]
        section.opLine = ShowTool.line(.upcoming, op: op, parts: [parts.compactMap(\.self).joined(separator: "; ")])
        return ShowTool.output(card, section: section, isEmpty: charges.isEmpty && incomes.isEmpty)
    }
    
    private func span(of op: AssistantOp, today: Date, calendar: Calendar) -> Span {
        let parser = AIValueParser(calendar: calendar)
        let start = max(parser.day(from: op.from) ?? today, today)
        let from = start == today ? "" : calendar.dayString(from: start)
        
        guard let last = parser.day(from: op.to), last >= start, let gap = calendar.dateComponents([.day], from: start, to: last).day else {
            let days = op.days > 0 ? min(op.days, maxDays) : defaultDays
            return Span(start: start, days: days, query: ShowQuery(from: from, days: days))
        }
        return Span(start: start, days: min(gap + 1, maxDays), query: ShowQuery(from: from, to: op.to))
    }
}
