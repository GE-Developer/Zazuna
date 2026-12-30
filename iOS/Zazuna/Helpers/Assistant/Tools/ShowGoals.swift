//
//  ShowGoals.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct ShowGoals: AssistantTool {
    private struct Entry {
        let goal: Goal
        let moves: [GoalMove]
        let saved: Decimal
        let left: Decimal
        let status: GoalStatus
        let need: Decimal?
    }
    
    private let itemLimit = 20
    private let historyLimit = 5
    private let latelyLabel = "put aside a month lately"
    
    func run(_ op: AssistantOp, maps: ContextMaps, snapshot: AssistantSnapshot) -> ToolOutput {
        let moves = Dictionary(grouping: snapshot.moves, by: \.goalID).mapValues { latest($0) }
        let entry = { (goal: Goal) in self.entry(of: goal, moves: moves[goal.id] ?? [], snapshot: snapshot) }
        guard op.ref > 0 else { return list(of: snapshot.screenGoals.map { entry($0) }, op: op, snapshot: snapshot) }
        
        guard let goal = maps.goals[op.ref].flatMap({ id in snapshot.goals.first { $0.id == id } }) else {
            return ShowTool.missing(ShowTool.card(.goals, snapshot: snapshot), op: op)
        }
        return detail(of: entry(goal), op: op, snapshot: snapshot)
    }
    
    // MARK: - List
    
    private func list(of entries: [Entry], op: AssistantOp, snapshot: AssistantSnapshot) -> ToolOutput {
        let currency = snapshot.currency
        let convert = currency.conversion
        let totals = GoalTotals()
        let active = entries.filter { !$0.goal.isCompleted }
        let saved = totals.saved(active.map { (goal: $0.goal, saved: $0.saved) }, convert: convert)
        let targets = totals.targets(of: active.map(\.goal), convert: convert)
        let need = totals.needPerMonth(active.map { (goal: $0.goal, need: $0.need) }, convert: convert)
        let overdueCount = active.filter { $0.status == .overdue }.count
        let money = { (amount: Decimal) in AssistantResults.money(amount, code: currency.baseCode) }
        let period = AskedPeriod(op, snapshot: snapshot)
        var card = ShowTool.card(.goals, snapshot: snapshot)
        var section = ResultSection(
            opLine: ShowTool.line(.goals, op: op, parts: ["rows as the Goals screen orders them: reached first, then by deadline"]),
            rows: [],
            facts: []
        )
        
        if let period, !entries.isEmpty {
            section.facts = show(period, moves: latest(entries.flatMap(\.moves)), code: currency.baseCode, row: nil, in: &card, snapshot: snapshot)
        } else {
            card.figures = [
                CardFigure(key: .saved, value: money(saved.amount)),
                targets.map { CardFigure(key: .target, value: money($0)) },
                need.map { CardFigure(key: .needPerMonth, value: money($0)) },
                CardFigure(key: .count, value: .count(active.count)),
                saved.excludedCount > 0 ? CardFigure(key: .noRate, value: .count(saved.excludedCount)) : nil
            ].compactMap(\.self)
            card.items = entries.prefix(itemLimit).map { .goal($0.goal.id) }
        }
        
        section.facts += [
            ResultFact(label: "saved in goals in total", value: money(saved.amount)),
            targets.map { ResultFact(label: "targets of goals in total", value: money($0)) },
            need.map { ResultFact(label: "need a month in total, goals", value: money($0)) },
            ResultFact(label: "active goals", value: .count(active.count)),
            overdueCount > 0 ? ResultFact(label: "overdue goals", value: .count(overdueCount)) : nil,
            saved.excludedCount > 0 ? ResultFact(label: "goals without a rate, left out of their totals", value: .count(saved.excludedCount)) : nil
        ].compactMap(\.self)
        
        for entry in entries {
            guard let row = AssistantResults.add(ResultRow(name: entry.goal.name, codes: ["goal"]), to: &section, merges: false) else { break }
            let moved = period.map { period in entry.moves.filter { period.contains($0.day) } } ?? []
            let figures = figures(of: entry, snapshot: snapshot) + (moved.isEmpty ? [] : self.figures(of: moved, code: entry.goal.currencyCode, snapshot: snapshot))
            section.facts += ShowTool.facts(of: figures, row: row, currency: currency)
            if entry.need != nil {
                section.facts.append(ResultFact(row: row, label: latelyLabel, value: AssistantResults.money(lately(of: entry, snapshot: snapshot), code: entry.goal.currencyCode)))
            }
        }
        
        return ShowTool.output(card, section: section, isEmpty: entries.isEmpty)
    }
    
    // MARK: - One Goal
    
    private func detail(of entry: Entry, op: AssistantOp, snapshot: AssistantSnapshot) -> ToolOutput {
        let calendar = snapshot.calendar
        let currency = snapshot.currency
        let calculator = GoalCalculator(calendar: calendar)
        let goal = entry.goal
        let code = goal.currencyCode
        let reached = calculator.reachedDay(of: goal, moves: entry.moves, exchange: currency.exchange)
        let pace = AskedPace(op, left: entry.left, code: code, snapshot: snapshot)
        var card = ShowTool.card(.goals, snapshot: snapshot)
        var section = ResultSection(opLine: "", rows: [], facts: [])
        
        let row = AssistantResults.add(ResultRow(name: goal.name, codes: ["goal"]), to: &section)
        card.target = .goal(goal.id)
        card.figures = figures(of: entry, snapshot: snapshot) + [reached.map { CardFigure(key: .reachedOn, value: .day(calendar.dayString(from: $0))) }].compactMap(\.self)
        card.items = entry.moves.prefix(historyLimit).map { .goalMove($0.id) }
        
        section.facts = ShowTool.facts(of: card.figures + pace.figures, row: row, currency: currency)
        section.facts += goal.target == nil ? [ResultFact(row: row, label: "target", value: .text("not set"))] : []
        section.facts += pace.facts(lately: lately(of: entry, snapshot: snapshot), label: latelyLabel, row: row)
        if let period = AskedPeriod(op, snapshot: snapshot) {
            section.facts += show(period, moves: entry.moves, code: code, row: row, in: &card, snapshot: snapshot)
        }
        section.opLine = ShowTool.line(.goals, op: op, parts: (row.map { [AssistantResults.handle(of: $0)] } ?? []) + pace.notes)
        pace.show(in: &card)
        return ShowTool.output(card, section: section)
    }
    
    // MARK: - Period
    
    private func show(_ period: AskedPeriod, moves: [GoalMove], code: String, row: Int?, in card: inout ShowCard, snapshot: AssistantSnapshot) -> [ResultFact] {
        let shown = moves.filter { period.contains($0.day) }
        let figures = figures(of: shown, code: code, snapshot: snapshot)
        let fact = period.show(figures, items: shown.map { .goalMove($0.id) }, first: shown.last?.day, limit: itemLimit, in: &card)
        return [fact] + ShowTool.facts(of: figures, row: row, currency: snapshot.currency)
    }
    
    private func figures(of moves: [GoalMove], code: String, snapshot: AssistantSnapshot) -> [CardFigure] {
        let moved = balance(of: moves, code: code, snapshot: snapshot)
        return [
            CardFigure(key: .putAside, value: AssistantResults.money(moved.deposited, code: code)),
            moved.withdrawn > 0 ? CardFigure(key: .takenOut, value: AssistantResults.money(moved.withdrawn, code: code)) : nil,
            moved.excludedCount > 0 ? CardFigure(key: .noRate, value: .count(moved.excludedCount)) : nil
        ].compactMap(\.self)
    }
    
    // MARK: - Facts
    
    private func entry(of goal: Goal, moves: [GoalMove], snapshot: AssistantSnapshot) -> Entry {
        let calculator = GoalCalculator(calendar: snapshot.calendar)
        let saved = balance(of: moves, code: goal.currencyCode, snapshot: snapshot).saved
        let status = calculator.status(of: goal, saved: saved, today: snapshot.today)
        
        return Entry(
            goal: goal,
            moves: moves,
            saved: saved,
            left: status == .completed ? 0 : calculator.remaining(of: goal, saved: saved) ?? 0,
            status: status,
            need: status == .saving ? calculator.monthlyNeed(of: goal, saved: saved, today: snapshot.today) : nil
        )
    }
    
    private func lately(of entry: Entry, snapshot: AssistantSnapshot) -> Decimal {
        GoalCalculator(calendar: snapshot.calendar)
            .monthlyDeposits(entry.moves, code: entry.goal.currencyCode, today: snapshot.today, exchange: snapshot.currency.exchange)
    }
    
    private func figures(of entry: Entry, snapshot: AssistantSnapshot) -> [CardFigure] {
        let calendar = snapshot.calendar
        let goal = entry.goal
        let money = { (amount: Decimal) in AssistantResults.money(amount, code: goal.currencyCode) }
        
        return [
            CardFigure(key: .status, value: .text(AssistantContext.code(of: entry.status))),
            CardFigure(key: .saved, value: money(entry.saved)),
            goal.target.map { CardFigure(key: .target, value: money($0)) },
            GoalCalculator(calendar: calendar).remaining(of: goal, saved: entry.saved).map { CardFigure(key: .left, value: money($0)) },
            entry.need.map { CardFigure(key: .needPerMonth, value: money($0)) },
            goal.deadline.map { CardFigure(key: .deadline, value: .day(calendar.dayString(from: $0))) }
        ].compactMap(\.self)
    }
    
    private func latest(_ moves: [GoalMove]) -> [GoalMove] {
        moves.sorted { ($0.day, $0.createdAt) > ($1.day, $1.createdAt) }
    }
    
    private func balance(of moves: [GoalMove], code: String, snapshot: AssistantSnapshot) -> GoalBalance {
        GoalCalculator(calendar: snapshot.calendar).balance(of: moves, code: code, exchange: snapshot.currency.exchange)
    }
}
