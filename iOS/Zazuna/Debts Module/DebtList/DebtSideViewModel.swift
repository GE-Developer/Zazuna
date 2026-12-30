//
//  DebtSideViewModel.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class DebtSideViewModel {
    var items: [DebtItem] {
        let group = self.group
        let items = activeItems.map { item in
            var item = item
            item.color = group.color(of: item.debt.id.uuidString, or: item.color)
            return item
        }
        
        return group.filtered(items, by: focusedShare) { $0.debt.id.uuidString }
    }
    
    var shares: [CostShare] {
        group.shares
    }
    
    var isOpen: Bool {
        !activeDebts.isEmpty
    }
    
    var isFocused: Bool {
        focusedShare != nil
    }
    
    var header: HeaderContent {
        HeaderContent(title: kind.title, amount: headerAmount, shares: shares, focus: focus, notes: shownSummary.footerNotes)
    }
    
    var needText: String? {
        totals
            .needPerMonth(items.map { (debt: $0.debt, need: $0.monthlyNeed) }, convert: currency.conversion)
            .flatMap { pace.need([$0], code: currency.baseCode) }
    }
    
    private var today = AppDependencies.now
    
    private var headerAmount: MoneyStrings {
        Formatters.current.money.roundedStrings(shownSummary.amount, code: currency.baseCode)
    }
    
    private var activeDebts: [Debt] {
        store.activeDebts.filter { $0.kind == kind }
    }
    
    private var activeItems: [DebtItem] {
        let debts = activeDebts
        let today = self.today
        let key: [AnyHashable] = [debts, store.revision, currency.rates, today, LanguageManager.shared.locale]
        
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
        group.share(id: focus.id)
    }
    
    private var shownSummary: CostSummary {
        totals.left(items.map { (debt: $0.debt, left: $0.leftAmount) }, convert: currency.conversion)
    }
    
    let kind: DebtKind
    let focus = ShareFocus()
    
    private let store = DebtStore.shared
    private let currency = CurrencyManager.shared
    private let factory = DebtItemFactory()
    private let calculator = DebtCalculator()
    private let totals = DebtTotals()
    private let shareFactory = ShareGroupFactory()
    private let itemCache = KeyedCache<[DebtItem]>()
    private let shareCache = KeyedCache<ShareGroup>()
    private let pace = PaceFormatter()
    
    init(kind: DebtKind) {
        self.kind = kind
    }
    
    func keepFocus() {
        focus.keep(in: shares)
    }
    
    func refreshToday() {
        today = AppDependencies.now
    }
    
    func revealLastAdded() {
        guard let debt = store.lastAdded, debt.kind == kind else { return }
        focus.reveal(debt.id.uuidString, in: group)
    }
}
