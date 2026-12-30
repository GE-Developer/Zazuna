//
//  ActTool.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct ActTool: AssistantTool {
    func run(_ op: AssistantOp, maps: ContextMaps, snapshot: AssistantSnapshot) -> ToolOutput {
        guard let action = op.action, let type = op.targetType else { return ToolOutput() }
        
        let currency = op.currency.uppercased()
        let isUsable = currency.isEmpty || snapshot.knownCodes.contains(currency)
        let sum = isUsable ? AIValueParser(calendar: snapshot.calendar).amount(from: op.amount) : nil
        let amount = [.adjustBalance, .receive, .markPaid].contains(action) ? sum : nil
        let code = amount == nil || currency.isEmpty ? nil : currency
        guard action != .adjustBalance else {
            let id = UUID()
            let card = ActionCard(action: action, rows: [WriteTarget(ref: .balanceRecord(id), createID: id)], amount: amount, currencyCode: code)
            return ToolOutput(cards: [.action(card)])
        }
        
        let resolution = AssistantSelector.resolve(op, type: type, maps: maps, snapshot: snapshot)
        if resolution.refs.isEmpty, let output = added(op, as: action, maps: maps, snapshot: snapshot) {
            return output
        }
        
        let rows = resolution.refs.map { row($0, action: action, amount: amount, code: code, snapshot: snapshot) }
        let named = action == .receive ? AIValueParser(calendar: snapshot.calendar).day(from: op.date) : nil
        let isBulk = op.all && [.pause, .resume].contains(action) && [.subscription, .bill, .regularIncome].contains(type)
        let card = ActionCard(
            action: action,
            rows: rows,
            amount: amount,
            currencyCode: code,
            isBulk: isBulk && rows.filter { !$0.isAlready }.count > 1 && !resolution.isNarrowed,
            isNarrowed: resolution.isNarrowed,
            isEvery: op.all,
            day: named.map { snapshot.calendar.dayString(from: $0) },
            query: AssistantSelector.query(of: op, type: type, maps: maps, calendar: snapshot.calendar)
        )
        return ToolOutput(cards: [.action(card)], isEmpty: rows.isEmpty)
    }
    
    static func isAlready(_ ref: TargetRef, action: ActKind, amount: Decimal? = nil, code: String? = nil, snapshot: AssistantSnapshot) -> Bool {
        let id = ActState.recordID(of: ref)
        return ActState.of(
            ref,
            action: action,
            payment: snapshot.payments.first { $0.id == id },
            plan: snapshot.plans.first { $0.id == id },
            goal: snapshot.goals.first { $0.id == id },
            received: snapshot.incomes.filter { $0.planID == id },
            amount: amount,
            code: code,
            calendar: snapshot.calendar
        ) == .settled
    }
    
    private func added(_ op: AssistantOp, as action: ActKind, maps: ContextMaps, snapshot: AssistantSnapshot) -> ToolOutput? {
        let asked: (type: DraftType, item: TargetRef?)? = switch action {
        case .receive: (.income, maps.plans[op.ref].map { .plan($0) })
        case .markPaid: (.spend, maps.payments[op.ref].map { .payment($0) })
        default: nil
        }
        guard let asked, AIValueParser(calendar: snapshot.calendar).amount(from: op.amount) != nil else { return nil }
        
        let record = DraftFields(
            type: asked.type,
            title: op.words.first ?? asked.item.flatMap { RecordWords.title(of: $0, snapshot: snapshot) } ?? "",
            amount: op.amount,
            currency: op.currency,
            date: op.date
        )
        return AddTool().run(AssistantOp(kind: .add, records: [record]), maps: maps, snapshot: snapshot)
    }
    
    private func row(_ ref: TargetRef, action: ActKind, amount: Decimal?, code: String?, snapshot: AssistantSnapshot) -> WriteTarget {
        let isAlready = Self.isAlready(ref, action: action, amount: amount, code: code, snapshot: snapshot)
        return WriteTarget(
            ref: ref,
            createID: action == .repeatToday ? UUID() : nil,
            isAlready: isAlready,
            effect: isAlready ? nil : effect(of: ref, action: action, snapshot: snapshot)
        )
    }
    
    private func effect(of ref: TargetRef, action: ActKind, snapshot: AssistantSnapshot) -> FactValue? {
        let calendar = snapshot.calendar
        let today = calendar.startOfDay(for: snapshot.today)
        switch (action, ref) {
        case (.pause, .payment(let id)):
            let payment = snapshot.payments.first { $0.id == id }
            let start = payment.flatMap { RecurrenceCalculator(calendar: calendar).pauseStart(for: $0, today: snapshot.today) } ?? today
            return .day(calendar.dayString(from: start))
        case (.pause, .plan), (.resume, .payment), (.resume, .plan):
            return .day(calendar.dayString(from: today))
        case (.markPaid, .charge(let id, let day)):
            guard let payment = snapshot.payments.first(where: { $0.id == id }), let paid = payment.paidAmounts[day] else { return nil }
            return .money(MoneyValue(amount: paid, code: payment.currencyCode))
        default:
            return nil
        }
    }
}
