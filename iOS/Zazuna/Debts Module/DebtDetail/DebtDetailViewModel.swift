//
//  DebtDetailViewModel.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class DebtDetailViewModel {
    var debt: Debt {
        store.debt(id: initialDebt.id) ?? initialDebt
    }
    
    var isDeleted: Bool {
        store.debt(id: initialDebt.id) == nil
    }
    
    var item: DebtItem {
        itemCache.value(for: cacheKey) { factory.item(for: debt, payments: payments, today: today) }
    }
    
    var hasPayments: Bool {
        !payments.isEmpty
    }
    
    var groups: [TotalGroup<DebtPaymentItem>] {
        groupCache.value(for: cacheKey) { factory.groups(of: payments, debt: debt, today: today) }
    }
    
    var isRepaid: Bool {
        item.status == .repaid
    }
    
    var isOverdue: Bool {
        item.status == .overdue
    }
    
    var title: String {
        debt.kind.title
    }
    
    var dueLine: String {
        guard !isOverdue else { return L10n("Goals.overdue") }
        return debt.dueDate.map { pace.due($0, today: today) } ?? L10n("Debts.due.none")
    }
    
    var footerText: String? {
        if isRepaid {
            return calculator.repaidDay(of: debt, payments: payments)
                .map { String(format: L10n("Debts.repaid.on"), dates.dayText($0, today: today)) }
        }
        
        let repaid = calculator.repaid(by: payments)
        let parts = [
            repaid > 0 ? String(format: L10n("Debts.repaid.amount"), money.trimmedStrings(repaid, code: debt.currencyCode).full) : nil,
            item.monthlyNeed.map { pace.monthly($0, code: debt.currencyCode) }
        ]
        let text = parts.compactMap(\.self).joined(separator: "\n")
        return text.isEmpty ? nil : text
    }
    
    var amountText: String {
        money.trimmedStrings(debt.amount, code: debt.currencyCode).full
    }
    
    var categoryText: String {
        debt.category.title
    }
    
    var dueText: String {
        debt.dueDate.map { days.string($0) } ?? L10n("Debts.due.none")
    }
    
    var addedText: String {
        days.string(debt.createdAt)
    }
    
    var leftTitle: String {
        debt.kind.leftTitle
    }
    
    var repaidTitle: String? {
        isRepaid ? L10n("Debts.repaid") : nil
    }
    
    var emptyTitle: String {
        L10n("Debts.Payments.Empty.title")
    }
    
    var emptyMessage: String {
        debt.kind.paymentsEmptyMessage
    }
    
    var payTitle: String {
        L10n("Debts.pay")
    }
    
    var aboutTitle: String {
        L10n("Debts.about")
    }
    
    var amountTitle: String {
        L10n("Debts.amount")
    }
    
    var dueTitle: String {
        L10n("Debts.due")
    }
    
    var addedTitle: String {
        L10n("AssetDetail.added")
    }
    
    private var today = AppDependencies.now
    
    private var payments: [DebtPayment] {
        store.payments(of: initialDebt.id)
    }
    
    private var cacheKey: [AnyHashable] {
        [store.revision, debt, today, LanguageManager.shared.locale]
    }
    
    private var days: DayFormatter {
        Formatters.current.day
    }
    
    private var dates: IncomeDateFormatter {
        Formatters.current.incomeDates
    }
    
    private var money: MoneyFormatter {
        Formatters.current.money
    }
    
    let actions = DebtActions()
    let paymentActions = DebtPaymentActions()
    let titles = CommonTitles()
    
    private let initialDebt: Debt
    private let store = DebtStore.shared
    private let factory = DebtItemFactory()
    private let calculator = DebtCalculator()
    private let pace = PaceFormatter()
    private let itemCache = KeyedCache<DebtItem>()
    private let groupCache = KeyedCache<[TotalGroup<DebtPaymentItem>]>()
    
    init(debt: Debt) {
        initialDebt = debt
    }
    
    func refreshToday() {
        today = AppDependencies.now
    }
    
    func addPayment() {
        actions.addRepayment(to: debt)
    }
    
    func edit() {
        actions.edit(debt)
    }
    
    func open(_ item: DebtPaymentItem) {
        paymentActions.edit(item.payment)
    }
    
    func requestDelete() {
        actions.requestDelete(debt)
    }
    
    func requestDelete(_ item: DebtPaymentItem) {
        paymentActions.requestDelete(item.payment)
    }
}
