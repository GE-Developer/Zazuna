//
//  ShowPlans.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct ShowPlans: AssistantTool {
    private let itemLimit = 20
    private let historyLimit = 5
    private let code = "regular income"
    
    func run(_ op: AssistantOp, maps: ContextMaps, snapshot: AssistantSnapshot) -> ToolOutput {
        let received = snapshot.incomes.filter { $0.planID != nil }
        guard op.showType != .expected else { return expected(received: received, op: op, snapshot: snapshot) }
        
        let period = op.period ?? .month
        var card = ShowTool.card(.plans, snapshot: snapshot)
        card.query = ShowQuery(period: period)
        
        if op.ref > 0 {
            guard let plan = maps.plans[op.ref].flatMap({ id in snapshot.plans.first { $0.id == id } }) else { return ShowTool.missing(card, op: op) }
            return detail(of: plan, received: received, card: card, op: op, snapshot: snapshot)
        }
        
        return list(received: received, period: period, card: card, op: op, snapshot: snapshot)
    }
    
    private func list(received: [Spend], period: CostPeriod, card: ShowCard, op: AssistantOp, snapshot: AssistantSnapshot) -> ToolOutput {
        let currency = snapshot.currency
        let schedule = IncomeScheduleCalculator(calendar: snapshot.calendar)
        let receipts = Dictionary(grouping: received) { $0.planID }
        let next = Dictionary(snapshot.plans.map { plan in
            (plan.id, schedule.nextDate(of: plan, received: receipts[plan.id] ?? [], today: snapshot.today))
        }) { first, _ in first }
        let active = snapshot.plans.filter { !$0.isArchived }
        let average = { (plans: [IncomePlan]) in
            TotalsCalculator(calendar: snapshot.calendar).summary(of: plans, period: period, today: snapshot.today, convert: currency.conversion)
        }
        let summary = average(active)
        let label = "average income a \(period.rawValue)"
        let ordered = active.sorted { first, second in
            let dates = (next[first.id].flatMap(\.self) ?? .distantFuture, next[second.id].flatMap(\.self) ?? .distantFuture)
            guard dates.0 == dates.1 else { return dates.0 < dates.1 }
            return first.name.localizedStandardCompare(second.name) == .orderedAscending
        } + snapshot.plans.filter(\.isArchived)
        let total = AssistantResults.money(summary.amount, code: currency.baseCode)
        var card = card
        var section = ResultSection(opLine: "", rows: [], facts: [ResultFact(label: label + " in total, active ones only", value: total)])
        
        card.figures = [CardFigure(key: .total, value: total), CardFigure(key: .count, value: .count(snapshot.plans.count))]
        if summary.excludedCount > 0 {
            card.figures.append(CardFigure(key: .noRate, value: .count(summary.excludedCount)))
            section.facts.append(ResultFact(label: "regular incomes without a rate, left out of the total", value: .count(summary.excludedCount)))
        }
        card.items = ordered.prefix(itemLimit).map { .plan($0.id) }
        
        for plan in ordered {
            guard let row = AssistantResults.add(row(of: plan), to: &section, merges: false) else { break }
            let own = average([plan]).amount
            section.facts += ShowTool.facts(of: figures(of: plan, next: next[plan.id].flatMap(\.self), snapshot: snapshot), row: row, currency: currency)
            section.facts += own > 0 ? [ResultFact(row: row, label: label, value: AssistantResults.money(own, code: currency.baseCode))] : []
        }
        
        section.opLine = ShowTool.line(.plans, op: op, parts: ["regular incomes", "rows by next date, soonest first, paused last"])
        return ShowTool.output(card, section: section, isEmpty: snapshot.plans.isEmpty)
    }
    
    private func detail(of plan: IncomePlan, received: [Spend], card: ShowCard, op: AssistantOp, snapshot: AssistantSnapshot) -> ToolOutput {
        let calendar = snapshot.calendar
        let schedule = IncomeScheduleCalculator(calendar: calendar)
        let own = received.filter { $0.planID == plan.id }
        let figures = figures(of: plan, next: schedule.nextDate(of: plan, received: own, today: snapshot.today), snapshot: snapshot)
        var card = card
        var section = ResultSection(opLine: "", rows: [], facts: [])
        
        let row = AssistantResults.add(row(of: plan), to: &section)
        section.facts = ShowTool.facts(of: figures, row: row, currency: snapshot.currency)
        
        let splits = snapshot.goals.compactMap { goal -> Int? in
            guard let amount = plan.goalSplits[goal.id], let split = AssistantResults.add(ResultRow(name: goal.name, codes: ["goal"]), to: &section) else { return nil }
            
            section.facts.append(ResultFact(row: split, label: "set aside from each income", value: AssistantResults.money(amount, code: plan.currencyCode)))
            return split
        }
        
        section.opLine = ShowTool.line(.plans, op: op, parts: [
            row.map { AssistantResults.handle(of: $0) },
            splits.isEmpty ? nil : "set aside rule " + AssistantResults.handles(of: splits)
        ].compactMap(\.self))
        card.target = .plan(plan.id)
        card.figures = figures
        card.items = schedule.history(of: plan, received: own, today: snapshot.today).prefix(historyLimit).map { entry in
            entry.spend.map { .income($0.id) } ?? .expected(plan: plan.id, day: calendar.dayString(from: entry.date))
        }
        return ShowTool.output(card, section: section)
    }
    
    private func expected(received: [Spend], op: AssistantOp, snapshot: AssistantSnapshot) -> ToolOutput {
        let calendar = snapshot.calendar
        let currency = snapshot.currency
        let schedule = IncomeScheduleCalculator(calendar: calendar)
        let expected = schedule.expected(of: snapshot.plans, received: received, today: snapshot.today)
        let summary = schedule.summary(of: expected, baseCode: currency.baseCode, convert: currency.conversion)
        let total = AssistantResults.money(summary.amount, code: currency.baseCode)
        let start = calendar.startOfDay(for: snapshot.today)
        var card = ShowTool.card(.expected, snapshot: snapshot)
        var section = ResultSection(opLine: "", rows: [], facts: [ResultFact(label: "expected incomes in total", value: total)])
        
        card.figures = [CardFigure(key: .expected, value: total), CardFigure(key: .count, value: .count(expected.count))]
        if summary.excludedCount > 0 {
            card.figures.append(CardFigure(key: .noRate, value: .count(summary.excludedCount)))
            section.facts.append(ResultFact(label: "expected incomes without a rate, left out of the total", value: .count(summary.excludedCount)))
        }
        card.items = expected.prefix(itemLimit).map { .expected(plan: $0.plan.id, day: calendar.dayString(from: $0.date)) }
        
        let rows = expected.compactMap { expectation -> (row: Int, amount: Decimal)? in
            let plan = expectation.plan
            guard let row = AssistantResults.add(ResultRow(name: plan.name, codes: [code]), to: &section) else { return nil }
            
            section.facts.append(ResultFact(row: row, label: expectation.date < start ? "overdue since" : "expected on", value: .day(calendar.dayString(from: expectation.date))))
            guard let amount = plan.amount else { return nil }
            section.facts += AssistantResults.money(amount, code: plan.currencyCode, label: "amount", row: row, currency: currency)
            return currency.toBase(amount, from: plan.currencyCode).map { (row: row, amount: $0) }
        }
        
        section.opLine = ShowTool.line(.expected, op: op, parts: [
            "this month and overdue",
            ["rows by date, oldest first", AssistantResults.extremes(of: rows)].compactMap(\.self).joined(separator: "; ")
        ])
        return ShowTool.output(card, section: section, isEmpty: expected.isEmpty)
    }
    
    private func row(of plan: IncomePlan) -> ResultRow {
        ResultRow(name: plan.name, codes: [code, plan.cycle.rawValue] + (plan.isArchived ? ["paused", "not in the total"] : []))
    }
    
    private func figures(of plan: IncomePlan, next: Date?, snapshot: AssistantSnapshot) -> [CardFigure] {
        [
            CardFigure(key: .status, value: .text(AssistantContext.state(of: plan, today: snapshot.today))),
            plan.amount.map { CardFigure(key: .amount, value: AssistantResults.money($0, code: plan.currencyCode)) },
            next.map { CardFigure(key: .nextIncome, value: .day(snapshot.calendar.dayString(from: $0))) }
        ].compactMap(\.self)
    }
}
