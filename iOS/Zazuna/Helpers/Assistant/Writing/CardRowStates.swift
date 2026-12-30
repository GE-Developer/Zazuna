//
//  CardRowStates.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
struct CardRowStates {
    private let incomeStore = SpendStore.incomes
    private let paymentStore = PaymentStore.shared
    private let planStore = IncomePlanStore.shared
    private let goalStore = GoalStore.shared
    private let debtStore = DebtStore.shared
    private let assetStore = AssetStore.shared
    private let categoryStore = CategoryStore.shared
    private let reader = RecordReader()
    private let bulkEditor = BulkEditor()
    private let rule = CategoryNameRule()
    private let recurrence = RecurrenceCalculator()
    
    func current(_ ref: TargetRef) -> CardRowState {
        reader.value(of: ref).map { $0 == .paidMark(nil) ? .gone : .ready } ?? .gone
    }
    
    func current(_ card: ActionCard) -> [CardRowState] {
        guard let proposal = card.proposal else { return card.rows.map { current($0, in: card) } }
        return bulkEditor.states(of: card.rows.map(\.ref), for: proposal)
    }
    
    func current(_ draft: DraftPayload) -> CardRowState {
        if draft.type == .category {
            guard let kind = draft.code.flatMap({ CategoryKind(rawValue: $0) }) else { return .gone }
            return rule.isValid(draft.title, kind: kind, among: categoryStore.categories, editing: nil) ? .ready : .already
        }
        if let created = draft.createdRef, reader.value(of: created) != nil {
            return .already
        }
        return hasParent(draft) ? .ready : .gone
    }
    
    func tapped(_ card: ActionCard) -> [CardRowState] {
        zip(card.rows, current(card)).map { $0.done && $1 != .gone ? .already : $1 }
    }
    
    func tapped(_ draft: DraftPayload) -> CardRowState {
        guard draft.done else { return current(draft) }
        guard let created = draft.createdRef else { return .already }
        return reader.value(of: created) == nil ? .gone : .already
    }
    
    private func current(_ row: WriteTarget, in card: ActionCard) -> CardRowState {
        guard ![.repeatToday, .adjustBalance].contains(card.action) else { return copyState(of: row) }
        
        let id = ActState.recordID(of: row.ref)
        let payment = id.flatMap { paymentStore.payment(id: $0) }
        let plan = planStore.plan(id: id)
        let state = ActState.of(
            row.ref,
            action: card.action,
            payment: payment,
            plan: plan,
            goal: goalStore.goal(id: id),
            received: plan.map { incomeStore.spends(ofPlan: $0.id) } ?? [],
            amount: card.amount,
            code: card.currencyCode,
            calendar: .zazuna
        )
        
        switch (state, card.action, row.ref) {
        case (.missing, _, _):
            return .gone
        case (_, .markPaid, .charge(_, let day)) where !isDue(payment, on: day):
            return .gone
        case (.settled, _, _):
            return .already
        case (.open, .receive, .expected(_, let day)), (.open, .skip, .expected(_, let day)):
            return isDue(plan, on: day) ? .ready : .gone
        case (.open, _, _):
            return .ready
        }
    }
    
    private func isDue(_ item: (some Recurring)?, on day: String) -> Bool {
        guard
            let item,
            let date = Calendar.zazuna.date(fromDay: day),
            let next = Calendar.zazuna.date(byAdding: .day, value: 1, to: date)
        else { return false }
        
        return !recurrence.dueDates(for: item, from: date, until: next).isEmpty
    }
    
    private func copyState(of row: WriteTarget) -> CardRowState {
        guard let copy = row.createdRef else { return .gone }
        guard reader.value(of: copy) == nil else { return .already }
        return copy == row.ref || reader.value(of: row.ref) != nil ? .ready : .gone
    }
    
    private func hasParent(_ draft: DraftPayload) -> Bool {
        switch draft.type {
        case .goalDeposit, .goalWithdrawal: draft.goalID.map { goalStore.goal(id: $0) != nil } ?? true
        case .repayment: debtStore.debt(id: draft.debtID) != nil
        case .ledgerEntry: draft.assetID.map { assetStore.asset(id: $0) != nil } ?? false
        default: true
        }
    }
}
