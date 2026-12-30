//
//  GoalDetailViewModel.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class GoalDetailViewModel {
    var goal: Goal {
        store.goal(id: initialGoal.id) ?? initialGoal
    }
    
    var isDeleted: Bool {
        store.goal(id: initialGoal.id) == nil
    }
    
    var item: GoalItem {
        itemCache.value(for: cacheKey) { factory.item(for: goal, moves: moves, today: today) }
    }
    
    var hasMoves: Bool {
        !moves.isEmpty
    }
    
    var groups: [TotalGroup<GoalMoveItem>] {
        groupCache.value(for: cacheKey) { factory.groups(of: moves, goal: goal, today: today) }
    }
    
    var isReached: Bool {
        item.status == .reached
    }
    
    var isCompleted: Bool {
        goal.isCompleted
    }
    
    var deadlineLine: String? {
        goal.deadline.map { pace.due($0, today: today) }
    }
    
    var footerText: String? {
        switch item.status {
        case .reached:
            return calculator.reachedDay(of: goal, moves: moves, exchange: currency.exchange)
                .map { String(format: L10n("Goals.reached.on"), dates.dayText($0, today: today)) }
        case .completed:
            return item.subtitle
        case .overdue, .saving:
            let left = calculator.remaining(of: goal, saved: item.savedAmount)
                .map { String(format: L10n("Goals.left"), money.roundedStrings($0, code: goal.currencyCode).full) }
            let parts = [left, item.monthlyNeed.map { pace.monthly($0, code: goal.currencyCode) }]
            let text = parts.compactMap(\.self).joined(separator: "\n")
            return text.isEmpty ? nil : text
        }
    }
    
    var excludedText: String? {
        item.isApproximate ? L10n("Goals.excluded") : nil
    }
    
    var targetText: String {
        goal.target.map { money.roundedStrings($0, code: goal.currencyCode).full } ?? L10n("Goals.target.none")
    }
    
    var deadlineText: String {
        goal.deadline.map { days.string($0) } ?? L10n("Goals.deadline.none")
    }
    
    var addedText: String {
        days.string(goal.createdAt)
    }
    
    var moveKinds: [GoalMoveKind] {
        item.savedAmount > 0 ? GoalMoveKind.allCases : [.deposit]
    }
    
    var savedTitle: String {
        L10n("Goals.saved")
    }
    
    var reachedTitle: String? {
        isReached ? L10n("Goals.done") : nil
    }
    
    var emptyTitle: String {
        L10n("Goals.Moves.Empty.title")
    }
    
    var emptyMessage: String {
        L10n("Goals.Moves.Empty.message")
    }
    
    var addTitle: String {
        L10n("Ledger.add")
    }
    
    var aboutTitle: String {
        L10n("Goals.about")
    }
    
    var targetTitle: String {
        L10n("Goals.target")
    }
    
    var deadlineTitle: String {
        L10n("Goals.deadline")
    }
    
    var addedTitle: String {
        L10n("Goals.created")
    }
    
    var completeTitle: String {
        L10n("Goals.complete")
    }
    
    var keepSavingTitle: String {
        L10n("Goals.keepSaving")
    }
    
    var restoreTitle: String {
        L10n("Goals.restore")
    }
    
    var completeHint: String {
        L10n("Goals.complete.hint")
    }
    
    var removeTitle: String {
        L10n("Goals.remove")
    }
    
    private var today = AppDependencies.now
    
    private var moves: [GoalMove] {
        moveStore.moves(of: initialGoal.id)
    }
    
    private var cacheKey: [AnyHashable] {
        [moveStore.revision, goal, currency.rates, today, LanguageManager.shared.locale]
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
    
    let actions = GoalActions()
    let moveActions = GoalMoveActions()
    let spendActions = SpendActions()
    let titles = CommonTitles()
    
    private let initialGoal: Goal
    private let store = GoalStore.shared
    private let moveStore = GoalMoveStore.shared
    private let currency = CurrencyManager.shared
    private let factory = GoalItemFactory()
    private let calculator = GoalCalculator()
    private let pace = PaceFormatter()
    private let itemCache = KeyedCache<GoalItem>()
    private let groupCache = KeyedCache<[TotalGroup<GoalMoveItem>]>()
    
    init(goal: Goal) {
        initialGoal = goal
    }
    
    // MARK: - Actions
    
    func refreshToday() {
        today = AppDependencies.now
    }
    
    func add(_ kind: GoalMoveKind) {
        actions.add(kind, to: goal)
    }
    
    func edit() {
        actions.edit(goal)
    }
    
    func complete() {
        actions.complete(goal)
    }
    
    func restore() {
        actions.restore(goal)
    }
    
    func requestDelete() {
        actions.requestDelete(goal)
    }
    
    // MARK: - Moves
    
    func open(_ item: GoalMoveItem) {
        if let income = item.income {
            spendActions.spendToShow = income
        } else {
            moveActions.edit(item.move)
        }
    }
    
    func requestDelete(_ item: GoalMoveItem) {
        moveActions.requestDelete(item.move)
    }
    
    func openTitle(of item: GoalMoveItem) -> String {
        item.income == nil ? titles.edit : L10n("Goals.openIncome")
    }
    
    func deleteTitle(of item: GoalMoveItem) -> String {
        item.income == nil ? moveActions.deletion.title : removeTitle
    }
}
