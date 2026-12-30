//
//  ActionCardFactory.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
struct ActionCardFactory {
    private var verb: String {
        switch action {
        case .pause: L10n("PaymentDetail.markInactive")
        case .resume: L10n("PaymentDetail.markActive")
        case .markPaid: L10n("PaidAmount.mark")
        case .receive: L10n("Income.mark")
        case .skip: L10n("Income.skip")
        case .unskip: L10n("Income.restore")
        case .complete: L10n("Goals.complete")
        case .reopen: L10n("Goals.restore")
        case .repeatToday: L10n("Spends.repeat")
        case .adjustBalance: L10n("Balance.adjust")
        case .change: L10n("Assistant.apply")
        }
    }
    
    private var doneText: String {
        switch action {
        case .pause: L10n("Assistant.done.paused")
        case .resume: L10n("Assistant.done.resumed")
        case .markPaid, .adjustBalance, .change: L10n("Assistant.saved")
        case .receive: L10n("Assistant.done.received")
        case .skip: L10n("Assistant.done.skipped")
        case .unskip: L10n("Assistant.done.unskipped")
        case .complete: L10n("Assistant.done.completed")
        case .reopen: L10n("Assistant.done.reopened")
        case .repeatToday: L10n("Assistant.done.repeated")
        }
    }
    
    let action: ActKind
    let writer: CardWriter
    let rows: CardRowFactory
    let values: CardValueFormatter
    let lines: ChangeLineFactory
    var ops: (@MainActor () -> CardOpFactory)?
    
    private let plans = IncomePlanStore.shared
    private let incomes = SpendStore.incomes
    private let payments = PaymentStore.shared
    private let balance = BalanceService.shared
    private let currency = CurrencyManager.shared
    private let titles = CommonTitles()
    
    func item(for card: ActionCard, id: UUID) -> ActionCardItem {
        let list = action == .change ? changeList(of: card) : actionList(of: card)
        return ActionCardItem(id: id, summary: list.summary(verb: verb), list: list)
    }
    
    // MARK: - Lists
    
    private func changeList(of card: ActionCard) -> WriteListItem {
        let states = writer.states(of: card)
        let isOpen = writer.canChange(card)
        let excluded = Set(card.excluded)
        let rows = card.rows.enumerated().map { index, target in
            row(of: target, id: index, state: states[index], card: card, isTicked: isOpen ? !excluded.contains(index) : nil)
        }
        let ticks = rows.compactMap(\.isTicked)
        let count = ticks.filter { $0 }.count
        let hasButton = !ticks.isEmpty && (count > 0 || !states.contains(.done))
        let lines = card.proposal.map { self.lines.items(for: $0) } ?? []
        return list(of: card, rows: rows, button: hasButton ? changeButton(count: count, lines: lines) : nil, lines: lines)
    }
    
    private func actionList(of card: ActionCard) -> WriteListItem {
        let states = writer.states(of: card)
        let readyCount = states.filter { $0 == .ready }.count
        let isBulk = card.isBulk && readyCount > 1
        let rows = card.rows.enumerated().map { index, target in
            row(of: target, id: index, state: states[index], card: card, hasButton: !isBulk, isProminent: readyCount == 1)
        }
        let names = zip(states, rows).compactMap { $0 == .ready ? $1.record?.name : nil }
        return list(of: card, rows: rows, button: isBulk ? bulkButton(names: names) : nil)
    }
    
    private func list(of card: ActionCard, rows: [WriteRowItem], button: CardButtonItem?, lines: [ChangeLineItem] = []) -> WriteListItem {
        let shown = card.total.map { String(format: L10n("Assistant.countOf"), rows.count, $0) }
        return WriteListFactory(values: values, now: self.rows.now, ops: ops).item(
            rows: rows,
            button: button,
            isEvery: card.isEvery,
            note: shown ?? (card.isNarrowed ? L10n("Assistant.narrow") : nil),
            query: card.query,
            lines: lines
        )
    }
    
    private func changeButton(count: Int, lines: [ChangeLineItem]) -> CardButtonItem {
        let title = String(format: L10n("Assistant.changeCount"), count)
        return CardButtonItem(title: title, label: ([title] + lines.map { $0.text }).joined(separator: ", "), tap: .all, isProminent: true, isEnabled: count > 0)
    }
    
    private func bulkButton(names: [String]) -> CardButtonItem {
        let title = String(format: action == .pause ? L10n("Assistant.pauseAll") : L10n("Assistant.resumeAll"), names.count)
        return CardButtonItem(title: title, label: ([title] + names).joined(separator: ", "), tap: .all, isProminent: true)
    }
    
    // MARK: - Rows
    
    private func row(
        of target: WriteTarget,
        id: Int,
        state: CardRowState,
        card: ActionCard,
        isTicked: Bool? = nil,
        hasButton: Bool = false,
        isProminent: Bool = false
    ) -> WriteRowItem {
        let created = target.createdRef
        let isWritten = state == .done || state == .already
        let record = isWritten ? rows.item(for: created ?? target.ref, id: id) : record(of: target, id: id)
        let isGone = !record.isLocked && (state == .gone || record.isDeleted)
        let hasButton = hasButton && state == .ready && !isGone
        let tick = state == .ready && !isGone ? isTicked : nil
        let shown = tick == nil ? record : CardRowItem(id: id, ref: nil, name: record.name, content: record.content)
        let change = state == .ready ? paidChange(of: target, card: card) : nil
        
        return WriteRowItem(
            isTicked: tick,
            change: change,
            id: id,
            record: isGone ? nil : shown,
            effect: state == .ready && change == nil ? effect(of: target, card: card) : nil,
            status: record.isLocked ? nil : status(of: target, state: isGone ? .gone : state),
            button: hasButton ? CardButtonItem(title: verb, label: "\(verb) \(record.name)", tap: .row(id), isProminent: isProminent) : nil,
            editedRef: isWritten && action == .repeatToday ? created : nil
        )
    }
    
    private func record(of target: WriteTarget, id: Int) -> CardRowItem {
        guard action == .adjustBalance else { return rows.item(for: target.ref, id: id) }
        
        let summary = balance.current.map { BalanceItemFactory(calendar: values.calendar).header(of: $0.summary, baseCode: $0.baseCode).amount.full }
        let title = L10n("Balance.title")
        return CardRowItem(id: id, ref: nil, name: title, content: .value(title: title, value: summary ?? ""))
    }
    
    private func effect(of target: WriteTarget, card: ActionCard) -> String? {
        if let amount = card.amount {
            let own = code(of: target.ref)
            let named = card.currencyCode ?? own
            guard action != .markPaid || named == own else { return nil }
            
            let text = values.text(.money(MoneyValue(amount: amount, code: named)))
            return action == .adjustBalance ? String(format: L10n("Assistant.adjustTo"), text) : text
        }
        guard case .day? = target.effect else { return nil }
        return target.effect.map { String(format: L10n("Assistant.from"), values.text($0)) }
    }
    
    private func paidChange(of target: WriteTarget, card: ActionCard) -> ChangeLineItem? {
        guard
            action == .markPaid,
            case .charge(let id, let day) = target.ref,
            let payment = payments.payment(id: id),
            let paid = payment.paidAmounts[day],
            let amount = card.amount,
            (card.currencyCode ?? payment.currencyCode) == payment.currencyCode
        else { return nil }
        
        let texts = [paid, amount].map { values.text(.money(MoneyValue(amount: $0, code: payment.currencyCode))) }
        return ChangeLineItem(id: 0, title: titles.amount, before: texts[0], after: texts[1])
    }
    
    private func code(of ref: TargetRef) -> String {
        switch ref {
        case .charge(let id, _): payments.payment(id: id)?.currencyCode ?? currency.baseCode
        case .expected(let id, _): plans.plan(id: id)?.currencyCode ?? currency.baseCode
        default: currency.baseCode
        }
    }
    
    // MARK: - States
    
    private func status(of target: WriteTarget, state: CardRowState) -> CardStatusItem? {
        switch state {
        case .ready: nil
        case .gone: CardStatusItem(text: L10n("Assistant.gone"), isDone: false)
        case .done: CardStatusItem(text: doneText, isDone: true)
        case .already: alreadyStatus(of: target)
        }
    }
    
    private func alreadyStatus(of target: WriteTarget) -> CardStatusItem {
        switch action {
        case .pause: CardStatusItem(text: L10n("Assistant.already.paused"), isDone: false)
        case .resume: CardStatusItem(text: L10n("Assistant.already.active"), isDone: false)
        case .receive, .skip, .unskip: CardStatusItem(text: plannedText(of: target.ref), isDone: false)
        case .complete: CardStatusItem(text: L10n("Assistant.already.completed"), isDone: false)
        case .reopen: CardStatusItem(text: L10n("Assistant.already.open"), isDone: false)
        case .markPaid: CardStatusItem(text: L10n("Assistant.already.paid"), isDone: false)
        case .change: CardStatusItem(text: L10n("Assistant.already.set"), isDone: false)
        case .adjustBalance, .repeatToday: CardStatusItem(text: doneText, isDone: true)
        }
    }
    
    private func plannedText(of ref: TargetRef) -> String {
        guard case .expected(let id, let day) = ref else { return L10n("Assistant.already.expected") }
        guard plans.plan(id: id)?.skippedDays.contains(day) != true else { return L10n("Assistant.already.skipped") }
        
        let isReceived = incomes.spends(ofPlan: id).contains { AssistantSelector.planDay(of: $0, calendar: values.calendar) == day }
        return isReceived ? L10n("Assistant.already.received") : L10n("Assistant.already.expected")
    }
}
