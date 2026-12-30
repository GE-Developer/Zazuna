//
//  DraftsCardFactory.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
struct DraftsCardFactory {
    private var dates: IncomeDateFormatter {
        IncomeDateFormatter(calendar: values.calendar, locale: values.locale)
    }
    
    let writer: CardWriter
    let now: Date
    let rows: CardRowFactory
    let values: CardValueFormatter
    
    private let goals = GoalStore.shared
    private let debts = DebtStore.shared
    private let assets = AssetStore.shared
    private let categories = CategoryStore.shared
    private let catalog = ServiceCatalog.shared
    private let goalItems = GoalItemFactory()
    private let titles = CommonTitles()
    
    func item(for card: DraftsCard, id: UUID) -> DraftsCardItem {
        let states = card.drafts.map { writer.state(of: $0) }
        let buttonCount = zip(card.drafts, states).filter { $1 == .ready && !$0.needsGoal }.count
        let items = card.drafts.enumerated().map { row(of: $0.element, id: $0.offset, state: states[$0.offset], isProminent: buttonCount == 1) }
        let plainCount = zip(card.drafts, items).filter { $0.isPlainExpense && $1.button != nil }.count
        
        return DraftsCardItem(
            id: id,
            summary: items.map { summary(of: $0) }.joined(separator: ", "),
            rows: items,
            goals: items.contains { $0.isGoalNeeded } ? goals.activeGoals.map { goalItems.item(for: $0, today: now) } : [],
            goalTitle: L10n("Assistant.chooseGoal"),
            newGoalTitle: L10n("Goals.new"),
            moreTitle: String(format: L10n("Assistant.showAll"), items.count),
            button: plainCount > 1 ? CardButtonItem(title: String(format: L10n("Assistant.addAll"), plainCount), tap: .all, isProminent: true) : nil
        )
    }
    
    private func summary(of row: DraftRowItem) -> String {
        [row.record?.name ?? row.title, row.amount?.spokenText, row.status?.text].compactMap(\.self).joined(separator: ", ")
    }
    
    // MARK: - Rows
    
    private func row(of draft: DraftPayload, id: Int, state: CardRowState, isProminent: Bool) -> DraftRowItem {
        let isWritten = state == .done || state == .already
        let record = isWritten ? draft.createdRef.map { rows.item(for: $0, id: id) } : nil
        let isGone = state == .gone || record?.isDeleted == true
        let typeTitle = typeTitle(of: draft)
        let name = name(of: draft)
        let title = name.isEmpty ? typeTitle : name
        
        return DraftRowItem(
            id: id,
            type: draft.type,
            category: categories.category(id: draft.categoryID),
            service: draft.type.categoryKind?.paymentKind.flatMap { catalog.service(named: draft.title, for: $0) },
            title: title,
            details: [name.isEmpty ? nil : typeTitle, sideTitle(of: draft), draft.cycle?.title, categoryTitle(of: draft)].compactMap(\.self),
            marks: isWritten ? [] : marks(of: draft),
            amount: draft.amount.map { values.strings(MoneyValue(amount: $0, code: draft.currency)) },
            day: dayText(of: draft),
            record: isGone ? nil : record,
            status: status(of: draft, state: state, isGone: isGone),
            button: state == .ready && !draft.needsGoal ? button(for: draft, title: title, id: id, isProminent: isProminent) : nil,
            isGoalNeeded: state == .ready && draft.needsGoal
        )
    }
    
    private func button(for draft: DraftPayload, title: String, id: Int, isProminent: Bool) -> CardButtonItem {
        let isAdded = draft.isPlainExpense || draft.type == .category
        let verb = isAdded ? L10n("Assistant.add") : L10n("Assistant.review")
        return CardButtonItem(title: verb, label: "\(verb) \(title)", tap: .row(id), isProminent: isProminent)
    }
    
    private func status(of draft: DraftPayload, state: CardRowState, isGone: Bool) -> CardStatusItem? {
        guard !isGone else { return CardStatusItem(text: L10n("Assistant.gone"), isDone: false) }
        
        return switch state {
        case .already where draft.type == .category: CardStatusItem(text: L10n("Assistant.duplicate"), isDone: false)
        case .done, .already: CardStatusItem(text: L10n("Assistant.added"), isDone: true)
        case .ready, .gone: nil
        }
    }
    
    // MARK: - Texts
    
    private func typeTitle(of draft: DraftPayload) -> String {
        switch draft.type {
        case .spend: L10n("Assistant.type.spend")
        case .income: L10n("Assistant.type.income")
        case .subscription: PaymentKind.subscription.title
        case .bill: PaymentKind.expense.title
        case .regularIncome: L10n("Income.Plan.title")
        case .goalDeposit: GoalMoveKind.deposit.title
        case .goalWithdrawal: GoalMoveKind.withdrawal.title
        case .newGoal: L10n("Goals.new")
        case .debt: (draft.direction?.debtKind ?? .borrowed).title
        case .repayment: L10n("Debts.payment")
        case .asset: L10n("Ledger.asset")
        case .ledgerEntry: draft.direction == .income ? AssetEntryKind.income.title : AssetEntryKind.expense.title
        case .category: titles.category
        case .balance: L10n("Balance.title")
        }
    }
    
    private func name(of draft: DraftPayload) -> String {
        switch draft.type {
        case .goalDeposit, .goalWithdrawal: goals.goal(id: draft.goalID)?.name ?? ""
        case .repayment: debts.debt(id: draft.debtID)?.name ?? ""
        case .ledgerEntry: draft.assetID.flatMap { assets.asset(id: $0) }?.name ?? ""
        default: draft.title
        }
    }
    
    private func sideTitle(of draft: DraftPayload) -> String? {
        draft.type == .repayment ? debts.debt(id: draft.debtID)?.kind.title : nil
    }
    
    private func categoryTitle(of draft: DraftPayload) -> String? {
        switch draft.type {
        case .debt: draft.code.flatMap { DebtCategory(rawValue: $0) }?.title
        case .asset: draft.code.flatMap { AssetCategory(rawValue: $0) }?.title
        case .ledgerEntry: draft.code.flatMap { AssetEntryCategory(rawValue: $0) }?.title
        case .category: draft.code.flatMap { CategoryKind(rawValue: $0) }?.pluralTitle
        default: categories.category(id: draft.categoryID)?.title
        }
    }
    
    private func dayText(of draft: DraftPayload) -> String? {
        switch draft.type {
        case .newGoal: date(draft.deadline).map { PaceFormatter().due($0, today: now) }
        case .debt: date(draft.dueDay).map { PaceFormatter().due($0, today: now) }
        case .subscription, .bill, .regularIncome: date(draft.day).map { String(format: L10n("Assistant.from"), dates.dayText($0, today: now)) }
        default: date(draft.day).map { SpendDateFormatter(calendar: values.calendar, locale: values.locale).dayTitle($0, today: now) }
        }
    }
    
    private func date(_ day: String) -> Date? {
        values.calendar.date(fromDay: day)
    }
    
    private func marks(of draft: DraftPayload) -> [String] {
        let hints = AIMarkHints(marks: Set(draft.marks))
        let checks = [
            draft.type == .spend || draft.type == .income ? hints.note : hints.name,
            hints.debt,
            hints.debtKind,
            hints.amount,
            hints.category,
            hints.schedule
        ].compactMap(\.self)
        let isUnnamed = checks.isEmpty && !draft.marks.isEmpty && !draft.needsGoal
        return checks + (isUnnamed ? [L10n("Assistant.check")] : []) + (draft.duplicate == nil ? [] : [L10n("Assistant.duplicate")])
    }
}
