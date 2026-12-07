//
//  DebtListViewModel.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class DebtListViewModel {
    var items: [DebtItem] {
        let group = self.group
        let items = activeItems.map { item in
            var item = item
            item.color = group.color(of: item.debt.id.uuidString, or: item.color)
            return item
        }
        
        guard let share = focusedShare else { return items }
        return items.filter { group.contains($0.debt.id.uuidString, in: share) }
    }
    
    var repaidItems: [DebtItem] {
        isFocused ? [] : store.repaidDebts
            .map { (debt: $0, day: calculator.repaidDay(of: $0, payments: store.payments(of: $0.id)) ?? $0.createdAt) }
            .sorted { $0.day > $1.day }
            .map { factory.item(for: $0.debt, today: today) }
    }
    
    var lockedItems: [DebtItem] {
        isFocused ? [] : store.lockedDebts.map { factory.item(for: $0, repaid: 0, today: today) }
    }
    
    var shares: [CostShare] {
        group.shares
    }
    
    var hasDebts: Bool {
        store.hasDebts
    }
    
    var hasActiveDebts: Bool {
        !store.activeDebts.isEmpty
    }
    
    var lastAddedDebt: Debt? {
        store.lastAdded
    }
    
    var headerAmount: MoneyStrings {
        money.roundedStrings(shownSummary.amount, code: currency.baseCode)
    }
    
    var notes: [String] {
        shownSummary.footerNotes
    }
    
    var needText: String? {
        let needs = items.compactMap { item in
            item.monthlyNeed.flatMap { currency.convertToBase($0, from: item.debt.currencyCode) }
        }
        
        guard !needs.isEmpty else { return nil }
        return String(format: L10n("Goals.need"), money.roundedStrings(needs.reduce(0, +), code: currency.baseCode).full)
    }
    
    var headerTitle: String {
        L10n("Debts.left")
    }
    
    var repaidTitle: String {
        L10n("Debts.repaid.section")
    }
    
    var emptyTitle: String {
        L10n("Debts.Empty.title")
    }
    
    var emptyMessage: String {
        L10n("Debts.Empty.message")
    }
    
    var addTitle: String {
        L10n("Debts.add")
    }
    
    var payTitle: String {
        L10n("Debts.pay")
    }
    
    var editTitle: String {
        L10n("Payments.Menu.edit")
    }
    
    private var today = Date.now
    
    private var activeItems: [DebtItem] {
        let debts = store.activeDebts
        let key: [AnyHashable] = [debts, store.revision, currency.rates, today, LanguageManager.shared.locale]
        let today = self.today
        
        return itemCache.value(for: key) {
            let items = debts.map { factory.item(for: $0, today: today) }
            let repaid = Dictionary(uniqueKeysWithValues: debts.map { ($0.id, store.repaid(of: $0.id)) })
            let order = calculator.sorted(debts, repaid: repaid, today: today).map(\.id)
            return order.compactMap { id in items.first { $0.id == id } }
        }
    }
    
    private var group: ShareGroup {
        let items = activeItems
        let key: [AnyHashable] = [items, currency.baseCode, currency.rates]
        
        return shareCache.value(for: key) {
            shareFactory.debts(items)
        }
    }
    
    private var focusedShare: CostShare? {
        guard focus.id != nil else { return nil }
        return focus.share(in: shares)
    }
    
    private var isFocused: Bool {
        focusedShare != nil
    }
    
    private var shownSummary: CostSummary {
        isFocused ? shareFactory.debts(items).summary : group.summary
    }
    
    private var money: MoneyFormatter {
        Formatters.current.money
    }
    
    let actions = DebtActions()
    let focus = ShareFocus()
    let router = AppRouter.shared
    
    private let store = DebtStore.shared
    private let currency = CurrencyManager.shared
    private let factory = DebtItemFactory()
    private let calculator = DebtCalculator()
    private let shareFactory = ShareGroupFactory()
    private let itemCache = KeyedCache<[DebtItem]>()
    private let shareCache = KeyedCache<ShareGroup>()
    
    func keepFocus() {
        focus.keep(in: shares)
    }
    
    func refreshToday() {
        today = .now
    }
    
    func revealLastAdded() {
        guard let debt = store.lastAdded else { return }
        focus.reveal(debt.id.uuidString, in: group)
    }
}
