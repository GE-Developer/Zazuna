//
//  DebtFormViewModel.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class DebtFormViewModel {
    var debt: Debt
    var amount: AmountInput
    var initial: AmountInput
    var paywall: PaywallReason?
    
    var kind: DebtKind {
        get { debt.kind }
        set { change(kind: newValue) }
    }
    
    var category: DebtCategory {
        get { debt.category }
        set { change(category: newValue) }
    }
    
    var hasDueDate: Bool {
        get { debt.dueDate != nil }
        set { debt.dueDate = newValue ? debt.dueDate ?? defaultDueDate : nil }
    }
    
    var dueDate: Date {
        get { debt.dueDate ?? defaultDueDate }
        set { debt.dueDate = Calendar.zazuna.startOfDay(for: newValue) }
    }
    
    var categories: [DebtCategory] {
        DebtCategory.choices(for: debt.kind)
    }
    
    var title: String {
        isNew ? L10n("Debts.new") : L10n("Debts.edit")
    }
    
    var hasChanges: Bool {
        debt != initialDebt || amount.hasChanges || initial.hasChanges
    }
    
    var isDeleted: Bool {
        !isNew && store.debt(id: debt.id) == nil
    }
    
    var isCurrencyEditable: Bool {
        isNew || !store.hasPayments(debt.id)
    }
    
    var previewItem: DebtItem {
        factory.item(for: editedDebt, payments: previewPayments, today: AppDependencies.now)
    }
    
    var canSave: Bool {
        !editedDebt.name.isEmpty && editedDebt.amount > 0 && !isInitialOver && !isBelowRepaid
    }
    
    var amountHint: String? {
        guard isBelowRepaid else { return hints.amount }
        return String(format: L10n("Debts.amount.below"), money.trimmedStrings(repaid, code: debt.currencyCode).full)
    }
    
    var mainHint: String? {
        hints.name ?? hints.category
    }
    
    var initialHint: String? {
        isInitialOver ? L10n("Debts.initial.over") : nil
    }
    
    var dueSummary: String? {
        guard let dueDate = editedDebt.dueDate else { return nil }
        
        let months = Calendar.zazuna.monthCount(until: dueDate, today: AppDependencies.now)
        return pace.summary(months: months, monthly: previewItem.monthlyNeed, code: debt.currencyCode)
    }
    
    var kindTitle: String {
        L10n("Ledger.kind")
    }
    
    var amountTitle: String {
        L10n("Debts.amount")
    }
    
    var initialTitle: String {
        L10n("Debts.initial")
    }
    
    var dueTitle: String {
        L10n("Debts.due")
    }
    
    var dueDateTitle: String {
        L10n("Debts.due.by")
    }
    
    var deleteTitle: String {
        L10n("Debts.delete")
    }
    
    private var chosenCategory: DebtCategory?
    
    private var canAdd: Bool {
        isNew ? store.canAdd : store.allowsReopening(editedDebt, repaid: repaid)
    }
    
    private var repaid: Decimal {
        isNew ? 0 : store.repaid(of: debt.id)
    }
    
    private var isBelowRepaid: Bool {
        !isNew && editedDebt.amount > 0 && editedDebt.amount < repaid
    }
    
    private var editedDebt: Debt {
        var edited = debt
        edited.name = debt.name.trimmingCharacters(in: .whitespacesAndNewlines)
        edited.note = debt.note.trimmingCharacters(in: .whitespacesAndNewlines)
        edited.amount = amount.value ?? 0
        return edited
    }
    
    private var initialPayment: DebtPayment? {
        guard isNew, let value = initial.value, value > 0 else { return nil }
        return DebtPayment(debtID: debt.id, amount: value, currencyCode: debt.currencyCode)
    }
    
    private var isInitialOver: Bool {
        guard let payment = initialPayment else { return false }
        return payment.amount > editedDebt.amount
    }
    
    private var previewPayments: [DebtPayment] {
        isNew ? [initialPayment].compactMap(\.self) : store.payments(of: debt.id)
    }
    
    private var money: MoneyFormatter {
        Formatters.current.money
    }
    
    private var defaultDueDate: Date {
        let calendar = Calendar.zazuna
        let now = AppDependencies.now
        return calendar.date(byAdding: .year, value: 1, to: calendar.startOfDay(for: now)) ?? now
    }
    
    let actions = DebtActions()
    let titles = CommonTitles()
    let isNew: Bool
    let hints: AIMarkHints
    
    private let initialDebt: Debt
    private let store = DebtStore.shared
    private let haptics = HapticsManager.shared
    private let factory = DebtItemFactory()
    private let pace = PaceFormatter()
    
    init(debt: Debt, saved: Decimal? = nil, marks: Set<AIField> = []) {
        let start = DebtStore.shared.keepingRepaidCurrency(debt)
        self.debt = start
        hints = AIMarkHints(marks: marks)
        initialDebt = start
        isNew = DebtStore.shared.debt(id: debt.id) == nil && !DebtStore.shared.lockedDebts.contains { $0.id == debt.id }
        chosenCategory = isNew && start.category == .preferred(for: start.kind) ? nil : start.category
        amount = AmountInput(debt.amount > 0 ? debt.amount : nil)
        initial = AmountInput(isNew ? saved : nil)
    }
    
    func requestDelete() {
        actions.requestDelete(initialDebt)
    }
    
    func save() -> Bool {
        guard canSave else { return false }
        
        guard canAdd else {
            paywall = .debtLimit
            return false
        }
        
        return actions.save(editedDebt, initial: initialPayment)
    }
    
    private func change(kind: DebtKind) {
        guard kind != debt.kind else { return }
        
        debt.kind = kind
        debt.category = chosenCategory.map { .fitting($0, for: kind) } ?? .preferred(for: kind)
        haptics.play(.selection)
    }
    
    private func change(category: DebtCategory) {
        guard category != debt.category else { return }
        
        debt.category = category
        chosenCategory = category
        haptics.play(.selection)
    }
}
