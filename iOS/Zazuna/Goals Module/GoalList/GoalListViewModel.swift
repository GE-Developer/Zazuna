//
//  GoalListViewModel.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class GoalListViewModel {
    var items: [GoalItem] {
        let group = self.group
        let items = activeItems.map { item in
            var item = item
            item.color = group.color(of: item.goal.id.uuidString, or: item.color)
            return item
        }
        
        guard let share = focusedShare else { return items }
        return items.filter { group.contains($0.goal.id.uuidString, in: share) }
    }
    
    var completedItems: [GoalItem] {
        isFocused ? [] : store.completedGoals
            .sorted { ($0.completedAt ?? .distantPast) > ($1.completedAt ?? .distantPast) }
            .map { factory.item(for: $0, today: today) }
    }
    
    var lockedItems: [GoalItem] {
        isFocused ? [] : store.lockedGoals.map { factory.item(for: $0, balance: GoalBalance(), today: today) }
    }
    
    var shares: [CostShare] {
        group.shares
    }
    
    var hasGoals: Bool {
        store.hasGoals
    }
    
    var hasActiveGoals: Bool {
        !store.activeGoals.isEmpty
    }
    
    var lastAddedGoal: Goal? {
        store.lastAdded
    }
    
    var headerAmount: MoneyStrings {
        money.roundedStrings(shownSummary.amount, code: currency.baseCode)
    }
    
    var captionText: String {
        let targets = items.map { item in
            item.goal.target.flatMap { currency.convertToBase($0, from: item.goal.currencyCode) }
        }
        
        guard !targets.isEmpty, !targets.contains(nil) else { return headerTitle }
        return String(format: L10n("Goals.of"), money.roundedStrings(targets.compactMap(\.self).reduce(0, +), code: currency.baseCode).full)
    }
    
    var needText: String? {
        let needs = items.compactMap { item in
            item.monthlyNeed.flatMap { currency.convertToBase($0, from: item.goal.currencyCode) }
        }
        
        guard !needs.isEmpty else { return nil }
        return String(format: L10n("Goals.need"), money.roundedStrings(needs.reduce(0, +), code: currency.baseCode).full)
    }
    
    var excludedText: String? {
        shownSummary.excludedText
    }
    
    var headerTitle: String {
        L10n("Goals.saved")
    }
    
    var completedTitle: String {
        L10n("Goals.completed")
    }
    
    var emptyTitle: String {
        L10n("Goals.Empty.title")
    }
    
    var emptyMessage: String {
        L10n("Goals.Empty.message")
    }
    
    var addTitle: String {
        L10n("Goals.add")
    }
    
    var editTitle: String {
        L10n("Payments.Menu.edit")
    }
    
    var completeTitle: String {
        L10n("Goals.complete")
    }
    
    var restoreTitle: String {
        L10n("Goals.restore")
    }
    
    private var today = Date.now
    
    private var activeItems: [GoalItem] {
        let key: [AnyHashable] = [store.activeGoals, moveStore.revision, currency.rates, today, LanguageManager.shared.locale]
        let goals = store.activeGoals
        let today = self.today
        
        return itemCache.value(for: key) {
            let items = goals.map { factory.item(for: $0, today: today) }
            let saved = Dictionary(uniqueKeysWithValues: items.map { ($0.id, $0.savedAmount) })
            let order = calculator.sorted(goals, saved: saved, today: today).map(\.id)
            return order.compactMap { id in items.first { $0.id == id } }
        }
    }
    
    private var group: ShareGroup {
        let items = activeItems
        let key: [AnyHashable] = [items, currency.baseCode, currency.rates]
        
        return shareCache.value(for: key) {
            shareFactory.goals(items)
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
        isFocused ? shareFactory.goals(items).summary : group.summary
    }
    
    private var money: MoneyFormatter {
        Formatters.current.money
    }
    
    let actions = GoalActions()
    let focus = ShareFocus()
    let router = AppRouter.shared
    
    private let store = GoalStore.shared
    private let moveStore = GoalMoveStore.shared
    private let currency = CurrencyManager.shared
    private let factory = GoalItemFactory()
    private let calculator = GoalCalculator()
    private let shareFactory = ShareGroupFactory()
    private let itemCache = KeyedCache<[GoalItem]>()
    private let shareCache = KeyedCache<ShareGroup>()
    
    func keepFocus() {
        focus.keep(in: shares)
    }
    
    func refreshToday() {
        today = .now
    }
    
    func revealLastAdded() {
        guard let goal = store.lastAdded else { return }
        focus.reveal(goal.id.uuidString, in: group)
    }
    
    func add(_ kind: GoalMoveKind, to goal: Goal) {
        actions.add(kind, to: goal)
    }
}
