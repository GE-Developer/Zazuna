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
        
        return group.filtered(items, by: focusedShare) { $0.goal.id.uuidString }
    }
    
    var completedItems: [GoalItem] {
        guard !isFocused else { return [] }
        return calculator.sortedByCompletion(store.completedGoals).map { factory.item(for: $0, today: today) }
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
    
    var header: HeaderContent {
        HeaderContent(title: headerTitle, amount: headerAmount, shares: shares, focus: focus, notes: [excludedText].compactMap(\.self))
    }
    
    var captionText: String {
        guard let targets = totals.targets(of: items.map(\.goal), convert: currency.conversion) else { return headerTitle }
        return String(format: L10n("Goals.of"), money.roundedStrings(targets, code: currency.baseCode).full)
    }
    
    var needText: String? {
        totals
            .needPerMonth(items.map { (goal: $0.goal, need: $0.monthlyNeed) }, convert: currency.conversion)
            .flatMap { pace.need([$0], code: currency.baseCode) }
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
        IncomeSegment.goals.addTitle
    }
    
    var completeTitle: String {
        L10n("Goals.complete")
    }
    
    var restoreTitle: String {
        L10n("Goals.restore")
    }
    
    private var today = AppDependencies.now
    
    private var headerTitle: String {
        L10n("Goals.saved")
    }
    
    private var headerAmount: MoneyStrings {
        money.roundedStrings(shownSummary.amount, code: currency.baseCode)
    }
    
    private var excludedText: String? {
        shownSummary.excludedText
    }
    
    private var activeItems: [GoalItem] {
        let goals = store.activeGoals
        let today = self.today
        let key: [AnyHashable] = [goals, moveStore.revision, currency.rates, today, LanguageManager.shared.locale]
        
        return itemCache.value(for: key) {
            let items = goals.map { factory.item(for: $0, today: today) }
            let saved = Dictionary(uniqueKeysWithValues: items.map { ($0.id, $0.savedAmount) })
            let order = calculator.sorted(goals, saved: saved).map(\.id)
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
        group.share(id: focus.id)
    }
    
    private var isFocused: Bool {
        focusedShare != nil
    }
    
    private var shownSummary: CostSummary {
        totals.saved(items.map { (goal: $0.goal, saved: $0.savedAmount) }, convert: currency.conversion)
    }
    
    private var money: MoneyFormatter {
        Formatters.current.money
    }
    
    let actions = GoalActions()
    let focus = ShareFocus()
    let router = AppRouter.shared
    let titles = CommonTitles()
    
    private let store = GoalStore.shared
    private let moveStore = GoalMoveStore.shared
    private let currency = CurrencyManager.shared
    private let factory = GoalItemFactory()
    private let calculator = GoalCalculator()
    private let totals = GoalTotals()
    private let shareFactory = ShareGroupFactory()
    private let itemCache = KeyedCache<[GoalItem]>()
    private let shareCache = KeyedCache<ShareGroup>()
    private let pace = PaceFormatter()
    
    func keepFocus() {
        focus.keep(in: shares)
    }
    
    func refreshToday() {
        today = AppDependencies.now
    }
    
    func revealLastAdded() {
        guard let goal = store.lastAdded else { return }
        focus.reveal(goal.id.uuidString, in: group)
    }
    
    func add(_ kind: GoalMoveKind, to goal: Goal) {
        actions.add(kind, to: goal)
    }
}
