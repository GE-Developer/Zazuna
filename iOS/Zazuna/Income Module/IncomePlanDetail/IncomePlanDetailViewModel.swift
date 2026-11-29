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
        schedule.nextDate(of: plan, received: received, today: today).map(days.string)
    }
    
    var categoryText: String {
        category?.title ?? L10n("Payments.Section.noCategory")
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
        actions.activityTitle(for: plan)
    }
    
    var pausedHint: String? {
        guard plan.isArchived, let start = plan.pauses.last?.start else { return nil }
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
    
    func goalName(of goal: Goal) -> String {
        goal.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? L10n("Goals.unnamed") : goal.name
    }
    
    var goalsTitle: String {
        L10n("Goals.split")
    }
    
    var noteTitle: String {
        L10n("Spends.note")
    }
    
    var historyTitle: String {
        L10n("Income.history")
    }
    
    var restoreTitle: String {
        L10n("Income.restore")
    }
    
    private var today = Date.now
    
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
    let titles = DetailTitles()
    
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
        today = .now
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
        pending.map(actions.openReceipt)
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
}
