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
    
    var hasDueDate: Bool {
        get { debt.dueDate != nil }
        set { debt.dueDate = newValue ? debt.dueDate ?? defaultDueDate : nil }
    }
    
    var dueDate: Date {
        get { debt.dueDate ?? defaultDueDate }
        set { debt.dueDate = Calendar.zazuna.startOfDay(for: newValue) }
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
        factory.item(for: editedDebt, payments: previewPayments, today: .now)
    }
    
    var canSave: Bool {
        !editedDebt.name.isEmpty && editedDebt.amount > 0 && !isInitialOver && !isBelowRepaid
    }
    
    var nameHint: String? {
        editedDebt.name.isEmpty ? L10n("Debts.name.hint") : nil
    }
    
    var amountHint: String? {
        if editedDebt.amount <= 0 { return L10n("Debts.amount.hint") }
        if isBelowRepaid { return String(format: L10n("Debts.amount.below"), money.trimmedStrings(repaid, code: debt.currencyCode).full) }
        return isCurrencyEditable ? nil : L10n("Debts.currency.locked")
    }
    
    var initialHint: String {
        isInitialOver ? L10n("Debts.initial.over") : L10n("Debts.initial.hint")
    }
    
    var dueSummary: String? {
        guard let dueDate = editedDebt.dueDate else { return nil }
        
        let months = L10n("\(calculator.monthCount(until: dueDate, today: .now)) Goals.months")
        guard let monthly = previewItem.monthlyNeed else { return months }
        return months + "\n" + factory.monthlyText(monthly, code: debt.currencyCode)
    }
    
    var unnamedTitle: String {
        L10n("Debts.unnamed")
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
    
    private var canAdd: Bool {
        let isOpening = isNew || store.reopens(editedDebt, repaid: repaid)
        return !isOpening || store.canAdd(isPremium: purchases.isPremium)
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
        return calendar.date(byAdding: .year, value: 1, to: calendar.startOfDay(for: .now)) ?? .now
    }
    
    let actions = DebtActions()
    let titles = FormTitles()
    let isNew: Bool
    
    private let initialDebt: Debt
    private let store = DebtStore.shared
    private let purchases = PurchaseManager.shared
    private let haptics = HapticsManager.shared
    private let factory = DebtItemFactory()
    private let calculator = DebtCalculator()
    
    init(debt: Debt) {
        self.debt = debt
        initialDebt = debt
        isNew = DebtStore.shared.debt(id: debt.id) == nil && !DebtStore.shared.lockedDebts.contains { $0.id == debt.id }
        amount = AmountInput(debt.amount > 0 ? debt.amount : nil)
        initial = AmountInput(nil)
    }
    
    func selectionChanged() {
        haptics.selectionChanged()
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
}
