//
//  CardWriter.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
final class CardWriter {
    private var payloads: [UUID: AssistantPayload] = [:]
    private var changingIDs: Set<UUID> = []
    
    let changes: ChangeRunner
    let spends: SpendActions
    let payments: PaymentActions
    let plans: IncomePlanActions
    let goals: GoalActions
    let moves: GoalMoveActions
    let debts: DebtActions
    let repayments: DebtPaymentActions
    let assets: AssetActions
    let entries: AssetEntryActions
    let balance: BalanceActions
    let categories: CategoryActions
    
    private let applySetting: @MainActor (SettingKey, String) -> Bool
    private let store = AssistantStore.shared
    private let deleter: CardDeleter
    private let rowStates = CardRowStates()
    private let spendStore = SpendStore.shared
    private let incomeStore = SpendStore.incomes
    private let paymentStore = PaymentStore.shared
    private let planStore = IncomePlanStore.shared
    private let goalStore = GoalStore.shared
    private let debtStore = DebtStore.shared
    private let entryStore = AssetEntryStore.shared
    private let balanceService = BalanceService.shared
    private let balanceSettings = BalanceSettings.shared
    private let purchases = PurchaseManager.shared
    private let currency = CurrencyManager.shared
    private let reader = RecordReader()
    private let bulkEditor = BulkEditor()
    private let titles = CommonTitles()
    private let armingDelay: TimeInterval = 0.5
    private let onCode = "on"
    private let bulkLimit = 20
    private let bulkActions: Set<ActKind> = [.pause, .resume]
    private let bulkTypes: Set<TargetType> = [.spend, .income, .subscription, .bill]
    
    init(applySetting: @escaping @MainActor (SettingKey, String) -> Bool) {
        let changes = ChangeRunner()
        self.changes = changes
        spends = SpendActions(changes: changes)
        payments = PaymentActions(changes: changes)
        plans = IncomePlanActions(changes: changes)
        goals = GoalActions(changes: changes)
        moves = GoalMoveActions(changes: changes)
        debts = DebtActions(changes: changes)
        repayments = DebtPaymentActions(changes: changes)
        assets = AssetActions(changes: changes)
        entries = AssetEntryActions(changes: changes)
        balance = BalanceActions(changes: changes)
        categories = CategoryActions(changes: changes)
        deleter = CardDeleter(
            changes: changes,
            spends: spends,
            payments: payments,
            plans: plans,
            goals: goals,
            moves: moves,
            debts: debts,
            repayments: repayments,
            assets: assets,
            entries: entries,
            balance: balance
        )
        self.applySetting = applySetting
    }
    
    func state(of row: WriteTarget) -> CardRowState {
        row.done ? .done : rowStates.current(row.ref)
    }
    
    func states(of card: ActionCard) -> [CardRowState] {
        zip(card.rows, rowStates.current(card)).map { $0.done ? .done : $1 }
    }
    
    func state(of draft: DraftPayload) -> CardRowState {
        draft.done ? .done : rowStates.current(draft)
    }
    
    func tap(_ tap: CardTap, in message: AssistantMessage, appearedAt: Date, now: Date) -> CardTapResult {
        guard now.timeIntervalSince(appearedAt) >= armingDelay else { return .ignored }
        guard purchases.isPremium else { return .paywall }
        
        let done = payloads[message.id].map { CardMarks.doneRows(of: $0) } ?? []
        let payload = CardMarks.marked(store.payload(of: message.id) ?? message.payload, rows: done)
        payloads[message.id] = payload
        switch payload {
        case .drafts(let card):
            return tapDrafts(tap, card: card, messageID: message.id, now: now)
        case .change(let card):
            return tapChange(card, messageID: message.id)
        case .action(let card):
            return tapAction(tap, card: card, messageID: message.id, now: now)
        case .deletion(let card):
            return tapDeletion(tap, card: card, messageID: message.id)
        case .show(let card) where card.isBalanceOff && tap == .turnOnBalance:
            return turnOnBalance(messageID: message.id)
        default:
            return .ignored
        }
    }
    
    func confirm(_ deletion: PendingDeletion) async -> Bool {
        guard case .deletion(let card)? = payloads[deletion.messageID] else { return false }
        
        let rows = deletion.rows.filter { card.rows.indices.contains($0) && !card.rows[$0].done }
        let found = rows.compactMap { row in reader.value(of: card.rows[row].ref).map { (row: row, value: $0) } }
        guard let first = found.first else { return false }
        
        guard found.count > 1 else {
            guard deleter.delete(first.value) else { return false }
            markDone([first.row], in: deletion.messageID)
            return true
        }
        
        let isDeleted = await deleter.delete(found.map { card.rows[$0.row].ref })
        let deleted = found.filter { reader.value(of: card.rows[$0.row].ref) == nil }
        markDone(deleted.map { $0.row }, in: deletion.messageID)
        return isDeleted
    }
    
    func canChange(_ card: ActionCard) -> Bool {
        guard card.isBulk, card.rows.count <= AssistantSelector.bulkEditLimit, let proposal = card.proposal else { return false }
        return bulkEditor.canApply(proposal)
    }
    
    func apply(_ change: PendingChange) async -> Bool {
        guard case .action(let card)? = payloads[change.messageID], let proposal = card.proposal else { return false }
        
        let rows = change.rows.filter { card.rows.indices.contains($0) && !card.rows[$0].done }
        guard !rows.isEmpty, changingIDs.insert(change.messageID).inserted else { return false }
        defer { changingIDs.remove(change.messageID) }
        
        let refs = rows.map { card.rows[$0].ref }
        let isSaved = await changes.run(.success) { try await bulkEditor.apply(proposal, to: refs) }
        let states = bulkEditor.states(of: refs, for: proposal)
        markDone(zip(rows, states).filter { $1 == .already }.map { $0.0 }, in: change.messageID)
        return isSaved
    }
    
    func bulkDeleteQuestion(for type: TargetType, count: Int) -> String {
        deleter.question(for: type, count: count)
    }
    
    func formClosed(_ request: FormRequest, isSaved: Bool) -> Bool {
        guard isSaved, let target = request.target, let current = reader.value(of: target), current != .paidMark(nil) else { return false }
        
        markDone([request.row], in: request.messageID)
        return true
    }
    
    // MARK: - Drafts
    
    private func tapDrafts(_ tap: CardTap, card: DraftsCard, messageID: UUID, now: Date) -> CardTapResult {
        switch tap {
        case .row(let row):
            guard card.drafts.indices.contains(row) else { return .ignored }
            return add(card.drafts[row], row: row, messageID: messageID, now: now)
        case .all:
            return addAll(card.drafts, messageID: messageID, now: now)
        case .goal(let row, let goalID):
            guard card.drafts.indices.contains(row) else { return .ignored }
            return choose(goalID, for: card, row: row, messageID: messageID)
        case .tick, .turnOnBalance:
            return .ignored
        }
    }
    
    private func add(_ draft: DraftPayload, row: Int, messageID: UUID, now: Date) -> CardTapResult {
        let state = rowStates.tapped(draft)
        guard state == .ready else { return result(of: state) }
        guard !draft.needsGoal else { return .ignored }
        
        if draft.type == .category {
            guard let kind = draft.code.flatMap({ CategoryKind(rawValue: $0) }) else { return .gone }
            return finish(categories.add(name: draft.title, kind: kind) != nil, rows: [row], in: messageID)
        }
        
        guard let record = DraftCodec.record(draft, lists: AssistantLists(calendar: .zazuna, now: now)) else { return .gone }
        if draft.isPlainExpense, case .spend(let spend) = record {
            return finish(spends.add([spend]), rows: [row], in: messageID)
        }
        guard let recordForm = form(for: record, marks: Set(draft.marks)) else { return .ignored }
        return form(recordForm, messageID: messageID, row: row, target: draft.createdRef)
    }
    
    private func addAll(_ drafts: [DraftPayload], messageID: UUID, now: Date) -> CardTapResult {
        let lists = AssistantLists(calendar: .zazuna, now: now)
        let found = drafts.indices.compactMap { row -> (row: Int, spend: Spend)? in
            let draft = drafts[row]
            guard draft.isPlainExpense, rowStates.tapped(draft) == .ready, case .spend(let spend)? = DraftCodec.record(draft, lists: lists) else { return nil }
            return (row, spend)
        }
        guard !found.isEmpty else { return .already }
        
        return finish(spends.add(found.map { $0.spend }), rows: found.map { $0.row }, in: messageID)
    }
    
    private func choose(_ goalID: UUID?, for card: DraftsCard, row: Int, messageID: UUID) -> CardTapResult {
        let draft = card.drafts[row]
        let state = rowStates.tapped(draft)
        guard state == .ready else { return result(of: state) }
        
        guard let goalID else {
            let goal = Goal(currencyCode: draft.currency.nonEmpty ?? currency.entryCode)
            return form(.goal(goal, saved: nil, marks: []), messageID: messageID, row: row, target: nil)
        }
        guard goalStore.activeGoals.contains(where: { $0.id == goalID }) else { return .gone }
        
        var chosen = card
        chosen.drafts[row].goalID = goalID
        chosen.drafts[row].needsGoal = false
        return replace(.drafts(chosen), of: messageID) ? .updated : .failed
    }
    
    private func form(for record: DraftRecord, marks: Set<AIField>) -> RecordForm? {
        switch record {
        case .spend(let spend): .spend(spend, original: nil, marks: marks)
        case .payment(let payment): .payment(payment, original: nil, isNew: true, marks: marks)
        case .incomePlan(let plan): .incomePlan(plan, marks: marks)
        case .goal(let goal, let saved): .goal(goal, saved: saved, marks: marks)
        case .goalMove(let move): .goalMove(move, original: nil, marks: marks)
        case .debt(let debt, let saved): .debt(debt, saved: saved, marks: marks)
        case .repayment(let payment): .repayment(payment, marks: marks)
        case .asset(let asset): .asset(asset, marks: marks)
        case .ledgerEntry(let entry): .ledgerEntry(entry, original: nil, marks: marks)
        case .category: nil
        }
    }
    
    // MARK: - Changes
    
    private func tapChange(_ card: ChangeCard, messageID: UUID) -> CardTapResult {
        guard let target = card.target else { return apply(card, messageID: messageID) }
        guard let stored = reader.value(of: target), stored != .paidMark(nil) else { return .gone }
        guard !card.done else { return .already }
        guard let proposal = card.proposal else { return .gone }
        
        switch stored {
        case .category(let category):
            guard category.title != proposal.title else { return .already }
            return finish(categories.rename(category, to: proposal.title), rows: [0], in: messageID)
        case .paidMark:
            guard case .charge(let id, let day) = target, let payment = paymentStore.payment(id: id), let date = Calendar.zazuna.date(fromDay: day) else { return .gone }
            return form(.paidAmount(payment, date: date, amount: proposal.amount), messageID: messageID, row: 0, target: target)
        default:
            guard let recordForm = editForm(stored, proposal: proposal) else { return .ignored }
            return form(recordForm, messageID: messageID, row: 0, target: target)
        }
    }
    
    private func apply(_ card: ChangeCard, messageID: UUID) -> CardTapResult {
        guard let key = card.setting else { return .ignored }
        guard !card.done else { return .already }
        
        let isOn = card.value == onCode
        guard key != .balance || balanceSettings.isOn != isOn else { return .already }
        guard applySetting(key, card.value) else { return .failed }
        
        markDone([0], in: messageID)
        return key == .balance && isOn ? correctionForm(messageID: messageID) : .done
    }
    
    private func editForm(_ stored: RecordValue, proposal: DraftPayload) -> RecordForm? {
        let marks = Set(proposal.marks)
        switch stored {
        case .spend(let spend):
            return .spend(proposal.applied(to: spend), original: spend, marks: marks)
        case .payment(let payment):
            return .payment(proposal.applied(to: payment), original: payment, isNew: false, marks: marks)
        case .plan(let plan):
            return .incomePlan(proposal.applied(to: plan), marks: marks)
        case .goal(let goal):
            return .goal(proposal.applied(to: goal), saved: nil, marks: marks)
        case .goalMove(let move):
            return .goalMove(proposal.applied(to: move), original: move, marks: marks)
        case .debt(let debt):
            return .debt(proposal.applied(to: debt, isRepaid: debtStore.hasPayments(debt.id)), saved: nil, marks: marks)
        case .repayment(let payment):
            return .repayment(proposal.applied(to: payment), marks: marks)
        case .asset(let asset):
            return .asset(proposal.applied(to: asset), marks: marks)
        case .ledgerEntry(let entry):
            return .ledgerEntry(proposal.applied(to: entry), original: entry, marks: marks)
        case .balanceRecord(let record):
            return .balance(balanceDraft(balanceService.editDraft(for: record), id: record.id, amount: proposal.amount, currencyCode: proposal.currency.nonEmpty), marks: marks)
        case .category, .paidMark:
            return nil
        }
    }
    
    // MARK: - Actions
    
    private func tapAction(_ tap: CardTap, card: ActionCard, messageID: UUID, now: Date) -> CardTapResult {
        switch tap {
        case .row(let row):
            guard card.rows.indices.contains(row) else { return .ignored }
            let state = rowStates.tapped(card)[row]
            guard state == .ready else { return result(of: state) }
            return act(card, row: row, messageID: messageID)
        case .tick(let row):
            return tick(row, of: card, messageID: messageID)
        case .all where card.action == .change:
            return changeTicked(card, messageID: messageID)
        case .all:
            guard card.isBulk, card.rows.count <= bulkLimit, bulkActions.contains(card.action) else { return .ignored }
            return toggleAll(card, messageID: messageID, now: now)
        case .goal, .turnOnBalance:
            return .ignored
        }
    }
    
    private func act(_ card: ActionCard, row: Int, messageID: UUID) -> CardTapResult {
        let target = card.rows[row]
        switch (card.action, target.ref) {
        case (.pause, .payment(let id)), (.resume, .payment(let id)):
            guard let payment = paymentStore.payment(id: id) else { return .gone }
            return finish(payments.toggleActivity(of: payment), rows: [row], in: messageID)
        case (.pause, .plan(let id)), (.resume, .plan(let id)):
            guard let plan = planStore.plan(id: id) else { return .gone }
            return finish(plans.toggleActivity(of: plan), rows: [row], in: messageID)
        case (.complete, .goal(let id)):
            guard let goal = goalStore.goal(id: id) else { return .gone }
            return finish(goals.complete(goal), rows: [row], in: messageID)
        case (.reopen, .goal(let id)):
            guard let goal = goalStore.goal(id: id) else { return .gone }
            return finish(goals.restore(goal), rows: [row], in: messageID)
        case (.receive, .expected(let id, let day)):
            return receive(planID: id, day: day, card: card, row: row, messageID: messageID)
        case (.skip, .expected(let id, let day)):
            guard let expectation = expectation(of: id, day: day) else { return .gone }
            return finish(plans.skip(expectation), rows: [row], in: messageID)
        case (.unskip, .expected(let id, let day)):
            guard let expectation = expectation(of: id, day: day) else { return .gone }
            return finish(plans.restore(expectation), rows: [row], in: messageID)
        case (.markPaid, .charge(let id, let day)):
            guard let payment = paymentStore.payment(id: id), let date = Calendar.zazuna.date(fromDay: day) else { return .gone }
            let amount = card.currencyCode == nil || card.currencyCode == payment.currencyCode ? card.amount : nil
            return form(.paidAmount(payment, date: date, amount: amount), messageID: messageID, row: row, target: target.ref)
        case (.repeatToday, .spend(let id)), (.repeatToday, .income(let id)):
            guard let copyID = target.createID, let spend = journal(of: target.ref).spend(id: id) else { return .gone }
            return finish(spends.repeatToday(spend, id: copyID), rows: [row], in: messageID)
        case (.repeatToday, .ledgerEntry(let id)):
            guard let copyID = target.createID, let entry = entryStore.entry(id: id) else { return .gone }
            return finish(entries.repeatToday(entry, id: copyID), rows: [row], in: messageID)
        case (.adjustBalance, .balanceRecord(let id)):
            guard balanceSettings.isOn || applySetting(.balance, onCode) else { return .failed }
            let draft = balanceDraft(balanceService.newDraft(), id: id, amount: card.amount, currencyCode: card.currencyCode)
            return form(.balance(draft, marks: []), messageID: messageID, row: row, target: target.ref)
        default:
            return .ignored
        }
    }
    
    private func receive(planID: UUID, day: String, card: ActionCard, row: Int, messageID: UUID) -> CardTapResult {
        guard let expectation = expectation(of: planID, day: day) else { return .gone }
        
        let named = card.day.flatMap { Calendar.zazuna.date(fromDay: $0) }
        switch plans.outcome(for: expectation, on: named) {
        case .ready where card.amount == nil:
            return finish(plans.receive(expectation, on: named), rows: [row], in: messageID)
        case .ready(var receipt), .needsAmount(var receipt):
            if let amount = card.amount {
                receipt.amount = amount
                receipt.currencyCode = card.currencyCode ?? expectation.plan.currencyCode
            }
            let marks: Set<AIField> = card.amount == nil ? [] : [.amount]
            return form(.spend(receipt, original: nil, marks: marks), messageID: messageID, row: row, target: .income(receipt.id))
        }
    }
    
    private func toggleAll(_ card: ActionCard, messageID: UUID, now: Date) -> CardTapResult {
        let states = rowStates.tapped(card)
        let rows = states.indices.filter { states[$0] == .ready }
        guard !rows.isEmpty else { return result(of: states) }
        
        let isToggled = changes.run(.light) {
            for row in rows {
                switch card.rows[row].ref {
                case .payment(let id): try payments.togglePause(of: id, today: now)
                case .plan(let id): try plans.togglePause(of: id, today: now)
                default: break
                }
            }
        }
        return finish(isToggled, rows: rows, in: messageID)
    }
    
    private func tick(_ row: Int, of card: ActionCard, messageID: UUID) -> CardTapResult {
        guard card.action == .change, card.rows.indices.contains(row), !changingIDs.contains(messageID) else { return .ignored }
        guard !card.rows[row].done else { return .already }
        
        var card = card
        if let index = card.excluded.firstIndex(of: row) {
            card.excluded.remove(at: index)
        } else {
            card.excluded.append(row)
        }
        return replace(.action(card), of: messageID) ? .updated : .failed
    }
    
    private func changeTicked(_ card: ActionCard, messageID: UUID) -> CardTapResult {
        guard canChange(card), !changingIDs.contains(messageID) else { return .ignored }
        
        let states = rowStates.tapped(card)
        let ready = states.indices.filter { states[$0] == .ready }
        guard !ready.isEmpty else { return result(of: states) }
        
        let rows = ready.filter { !card.excluded.contains($0) }
        guard !rows.isEmpty else { return .ignored }
        return .change(PendingChange(messageID: messageID, rows: rows, needsNotifications: card.proposal?.reminder.map { $0 != .none } ?? false))
    }
    
    private func turnOnBalance(messageID: UUID) -> CardTapResult {
        guard !balanceSettings.isOn else { return .already }
        guard applySetting(.balance, onCode) else { return .failed }
        return correctionForm(messageID: messageID)
    }
    
    private func correctionForm(messageID: UUID) -> CardTapResult {
        let draft = balanceService.newDraft()
        return form(.balance(draft, marks: []), messageID: messageID, row: 0, target: .balanceRecord(draft.id))
    }
    
    // MARK: - Deletions
    
    private func tapDeletion(_ tap: CardTap, card: DeletionCard, messageID: UUID) -> CardTapResult {
        switch tap {
        case .row(let row):
            guard card.rows.indices.contains(row) else { return .ignored }
            guard !card.rows[row].done else { return .already }
            guard let value = reader.value(of: card.rows[row].ref) else { return .gone }
            guard let message = deleter.message(for: value) else { return .ignored }
            return .confirm(PendingDeletion(id: UUID(), messageID: messageID, rows: [row], title: titles.delete, message: message, actionTitle: titles.delete))
        case .all:
            guard card.isBulk, card.rows.count <= bulkLimit, bulkTypes.contains(card.type) else { return .ignored }
            let rows = card.rows.indices.filter { !card.rows[$0].done && reader.value(of: card.rows[$0].ref) != nil }
            guard !rows.isEmpty else { return card.rows.contains { $0.done } ? .already : .gone }
            return .confirm(PendingDeletion(
                id: UUID(),
                messageID: messageID,
                rows: rows,
                title: deleter.question(for: card.type, count: rows.count),
                message: deleter.message(for: card.type, refs: rows.map { card.rows[$0].ref }),
                actionTitle: titles.delete
            ))
        case .tick, .goal, .turnOnBalance:
            return .ignored
        }
    }
    
    private func result(of state: CardRowState) -> CardTapResult {
        state == .gone ? .gone : .already
    }
    
    private func result(of states: [CardRowState]) -> CardTapResult {
        states.allSatisfy { $0 == .gone } ? .gone : .already
    }
    
    private func expectation(of planID: UUID, day: String) -> ExpectedIncome? {
        guard let plan = planStore.plan(id: planID), let date = Calendar.zazuna.date(fromDay: day) else { return nil }
        return ExpectedIncome(plan: plan, date: date)
    }
    
    private func journal(of ref: TargetRef) -> SpendStore {
        if case .income = ref { return incomeStore }
        return spendStore
    }
    
    // MARK: - Writing
    
    private func form(_ form: RecordForm, messageID: UUID, row: Int, target: TargetRef?) -> CardTapResult {
        .form(FormRequest(id: UUID(), messageID: messageID, row: row, form: form, target: target))
    }
    
    private func finish(_ isWritten: Bool, rows: [Int], in messageID: UUID) -> CardTapResult {
        guard isWritten else { return .failed }
        markDone(rows, in: messageID)
        return .done
    }
    
    private func markDone(_ rows: [Int], in messageID: UUID) {
        guard let payload = payloads[messageID] else { return }
        replace(CardMarks.marked(payload, rows: rows), of: messageID)
    }
    
    @discardableResult
    private func replace(_ payload: AssistantPayload, of messageID: UUID) -> Bool {
        payloads[messageID] = payload
        do {
            try store.replace(payload, of: messageID)
            return true
        } catch {
            Log.assistant.failure("Card not replaced", error)
            return false
        }
    }
    
    private func balanceDraft(_ draft: BalanceDraft, id: UUID, amount: Decimal?, currencyCode: String?) -> BalanceDraft {
        BalanceDraft(
            id: id,
            record: draft.record,
            isStart: draft.isStart,
            amount: amount ?? draft.amount,
            currencyCode: currencyCode ?? draft.currencyCode,
            computed: draft.computed,
            isApproximate: draft.isApproximate
        )
    }
}
