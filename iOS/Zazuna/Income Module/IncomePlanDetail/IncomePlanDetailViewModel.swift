//
//  IncomePlanDetailViewModel.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class IncomePlanDetailViewModel {
    var plan: IncomePlan {
        store.plan(id: initialPlan.id) ?? initialPlan
    }
    
    var isDeleted: Bool {
        store.plan(id: initialPlan.id) == nil
    }
    
    var category: PaymentCategory? {
        factory.category(of: plan)
    }
    
    var color: ShareColor {
        .category(index: category?.colorIndex)
    }
    
    var statusText: String {
        factory.dueText(of: plan, received: received, today: today)
    }
    
    var amount: MoneyStrings {
        factory.amount(of: plan)
    }
    
    var cycleText: String {
        plan.cycle.title
    }
    
    var nextDateText: String? {
        schedule.nextDate(of: plan, received: received, today: today).map { days.string($0) }
    }
    
    var categoryText: String {
        category?.title ?? PaymentCategory.noCategoryTitle
    }
    
    var firstDateText: String {
        days.string(plan.firstDate)
    }
    
    var history: [IncomeHistoryEntry] {
        schedule.history(of: plan, received: received, today: today)
    }
    
    var pendingDateText: String? {
        pending.map { days.string($0.date) }
    }
    
    var activityTitle: String {
        plan.activityTitle
    }
    
    var pausedHint: String? {
        guard let start = plan.pausedSince else { return nil }
        return String(format: L10n("Income.Plan.paused.hint"), days.string(start))
    }
    
    var nextTitle: String {
        L10n("Income.next")
    }
    
    var receiveTitle: String {
        L10n("Income.mark")
    }
    
    var firstDateTitle: String {
        L10n("Income.Plan.firstDate")
    }
    
    var goalSplits: [GoalPartItem] {
        goalStore.activeGoals.compactMap { goal in
            plan.goalSplits[goal.id].map { GoalPartItem(goal: goal, amount: Formatters.current.money.trimmedStrings($0, code: plan.currencyCode)) }
        }
    }
    
    var historyTitle: String {
        L10n("Income.history")
    }
    
    var restoreTitle: String {
        L10n("Income.restore")
    }
    
    private var today = AppDependencies.now
    
    private var received: [Spend] {
        incomeStore.spends(ofPlan: initialPlan.id)
    }
    
    private var pending: ExpectedIncome? {
        schedule.expected(of: [plan], received: received, today: today).first
    }
    
    private var days: DayFormatter {
        Formatters.current.day
    }
    
    let actions = IncomePlanActions()
    let spendActions = SpendActions()
    let titles = CommonTitles()
    
    private let initialPlan: IncomePlan
    private let store = IncomePlanStore.shared
    private let incomeStore = SpendStore.incomes
    private let goalStore = GoalStore.shared
    private let factory = IncomeItemFactory()
    private let schedule = IncomeScheduleCalculator()
    
    init(plan: IncomePlan) {
        initialPlan = plan
    }
    
    func refreshToday() {
        today = AppDependencies.now
    }
    
    func edit() {
        actions.edit(plan)
    }
    
    func toggleActivity() {
        actions.toggleActivity(of: plan)
    }
    
    func requestDelete() {
        actions.requestDelete(plan)
    }
    
    func receivePending() {
        guard let pending else { return }
        actions.openReceipt(pending)
    }
    
    func open(_ entry: IncomeHistoryEntry) {
        if let spend = entry.spend {
            spendActions.spendToShow = spend
        } else {
            actions.openReceipt(ExpectedIncome(plan: plan, date: entry.date))
        }
    }
    
    func canRestore(_ entry: IncomeHistoryEntry) -> Bool {
        entry.status == .skipped
    }
    
    func restore(_ entry: IncomeHistoryEntry) {
        actions.restore(ExpectedIncome(plan: plan, date: entry.date))
    }
    
    func dateText(of entry: IncomeHistoryEntry) -> String {
        days.string(entry.date)
    }
    
    func isOverdue(_ entry: IncomeHistoryEntry) -> Bool {
        entry.status == .expected && entry.date < Calendar.zazuna.startOfDay(for: today)
    }
    
    func statusText(of entry: IncomeHistoryEntry) -> String {
        factory.status(entry.status)
    }
    
    func amount(of entry: IncomeHistoryEntry) -> MoneyStrings {
        factory.amount(of: entry)
    }
    
    func goalName(of goal: Goal) -> String {
        goal.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? L10n("Goals.unnamed") : goal.name
    }
}
