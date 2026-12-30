//
//  ShowSignals.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct ShowSignals: AssistantTool {
    static let groupLimit = 10
    
    func run(_ op: AssistantOp, maps: ContextMaps, snapshot: AssistantSnapshot) -> ToolOutput {
        let finder = SignalFinder(snapshot: snapshot)
        let active = snapshot.payments.filter { AssistantContext.state(of: $0, today: snapshot.today, calendar: snapshot.calendar) == "active" }
        let rises = finder.rises(in: active)
        let twins = finder.twins(in: active)
        let repeats = finder.repeats()
        let goals = overdueGoals(in: snapshot)
        let debts = overdueDebts(in: snapshot)
        let unpriced = active.filter { $0.amount == nil }
        let groups: [(key: CardFigureKey, refs: [TargetRef])] = [
            (key: .risen, refs: rises.map { .payment($0.payment.id) }),
            (key: .twins, refs: twins.joined().map { .payment($0.id) }),
            (key: .repeats, refs: repeats.joined().map { .spend($0.id) }),
            (key: .overdueGoals, refs: goals.map { .goal($0.goal.id) }),
            (key: .overdueDebts, refs: debts.map { .debt($0.debt.id) }),
            (key: .unpriced, refs: unpriced.map { .payment($0.id) })
        ].filter { !$0.refs.isEmpty }
        var card = ShowTool.card(.signals, snapshot: snapshot)
        
        card.figures = groups.map { CardFigure(key: $0.key, value: .count($0.refs.count)) }
        card.items = groups.flatMap { $0.refs.prefix(Self.groupLimit) }
        
        let checked = [
            "checked price rises and repeated expenses of the last \(SignalFinder.days) days",
            "payments listed twice",
            "overdue goals and debts",
            "active payments without a price"
        ].joined(separator: ", ")
        var section = ResultSection(
            opLine: ShowTool.line(.signals, op: op, parts: [checked] + (groups.isEmpty ? ["nothing unusual found"] : [])),
            rows: [],
            facts: ShowTool.facts(of: card.figures, row: nil, currency: snapshot.currency)
        )
        
        finder.add(rises, to: &section)
        finder.add(twins, to: &section)
        add(repeats, to: &section, snapshot: snapshot)
        add(goals, to: &section, snapshot: snapshot)
        add(debts, to: &section, snapshot: snapshot)
        add(unpriced, to: &section)
        return ShowTool.output(card, section: section, isEmpty: groups.isEmpty)
    }
    
    private func overdueGoals(in snapshot: AssistantSnapshot) -> [(goal: Goal, saved: Decimal)] {
        let calculator = GoalCalculator(calendar: snapshot.calendar)
        return snapshot.savedGoals.filter { calculator.status(of: $0.goal, saved: $0.saved, today: snapshot.today) == .overdue }
    }
    
    private func overdueDebts(in snapshot: AssistantSnapshot) -> [(debt: Debt, left: Decimal)] {
        let calculator = DebtCalculator(calendar: snapshot.calendar)
        return snapshot.debtsLeft.filter { calculator.isOverdue($0.debt, repaid: $0.debt.amount - $0.left, today: snapshot.today) }
    }
    
    // MARK: - Rows
    
    private func add(_ repeats: [[Spend]], to section: inout ResultSection, snapshot: AssistantSnapshot) {
        for records in repeats {
            let spend = records[0]
            guard let row = AssistantResults.add(ResultRow(name: spend.note, codes: ["one-time expense"]), to: &section, merges: false) else { return }
            
            section.facts += AssistantResults.money(spend.amount, code: spend.currencyCode, label: "amount", row: row, currency: snapshot.currency)
            section.facts.append(ResultFact(row: row, label: "day", value: .day(snapshot.calendar.dayString(from: spend.day))))
            section.facts.append(ResultFact(row: row, label: "possible double record, times recorded", value: .count(records.count)))
        }
    }
    
    private func add(_ goals: [(goal: Goal, saved: Decimal)], to section: inout ResultSection, snapshot: AssistantSnapshot) {
        for (goal, saved) in goals {
            guard let row = AssistantResults.add(ResultRow(name: goal.name, codes: ["goal"]), to: &section, merges: false) else { return }
            
            let money = { (key: CardFigureKey, amount: Decimal) in CardFigure(key: key, value: AssistantResults.money(amount, code: goal.currencyCode)) }
            let figures = [
                CardFigure(key: .status, value: .text(AssistantContext.code(of: GoalStatus.overdue))),
                money(.saved, saved),
                goal.target.map { money(.left, max($0 - saved, 0)) },
                goal.deadline.map { CardFigure(key: .deadline, value: .day(snapshot.calendar.dayString(from: $0))) }
            ].compactMap(\.self)
            section.facts += ShowTool.facts(of: figures, row: row, currency: snapshot.currency)
        }
    }
    
    private func add(_ debts: [(debt: Debt, left: Decimal)], to section: inout ResultSection, snapshot: AssistantSnapshot) {
        for (debt, left) in debts {
            guard let row = AssistantResults.add(ResultRow(name: debt.name, codes: ["debt", debt.kind.rawValue, debt.category.rawValue]), to: &section, merges: false) else { return }
            
            let figures = [
                CardFigure(key: .status, value: .text(AssistantContext.code(of: DebtStatus.overdue))),
                CardFigure(key: .left, value: AssistantResults.money(left, code: debt.currencyCode)),
                debt.dueDate.map { CardFigure(key: .dueDate, value: .day(snapshot.calendar.dayString(from: $0))) }
            ].compactMap(\.self)
            section.facts += ShowTool.facts(of: figures, row: row, side: debt.kind, currency: snapshot.currency)
        }
    }
    
    private func add(_ payments: [Payment], to section: inout ResultSection) {
        for payment in payments {
            guard let row = AssistantResults.add(ResultRow(name: payment.name, codes: [KindCode(payment.kind).rawValue]), to: &section) else { return }
            section.facts.append(ResultFact(row: row, label: "price", value: .text("not set")))
        }
    }
}
