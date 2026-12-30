//
//  IncomeViewModel.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class IncomeViewModel {
    var isShowingCalculation = false
    
    var segment: IncomeSegment {
        get { router.incomeSegment }
        set { router.incomeSegment = newValue }
    }
    
    var period: CostPeriod {
        get { costSettings.incomePeriod }
        set { costSettings.incomePeriod = newValue }
    }
    
    var expectedItems: [ExpectedItem] {
        let today = self.today
        let plans = shown(planStore.plans)
        
        return schedule
            .expected(of: plans, received: incomeStore.planned(), today: today)
            .map { factory.item(for: $0, today: today) }
    }
    
    var pausedItems: [IncomePlanItem] {
        items(of: shown(planStore.plans.filter(\.isArchived)))
    }
    
    var shares: [CostShare] {
        group.shares
    }
    
    var lastAddedPlan: IncomePlan? {
        planStore.lastAdded
    }
    
    var hasPlans: Bool {
        !planStore.plans.isEmpty
    }
    
    var header: HeaderContent? {
        guard !search.isActive else { return nil }
        
        switch segment {
        case .recurring:
            guard !activePlans.isEmpty else { return nil }
            
            let summary = shownSummary
            return HeaderContent(
                title: periodTitle(of: period),
                amount: money.strings(summary.amount, code: currency.baseCode),
                shares: shares,
                focus: focus,
                notes: summary.footerNotes
            )
        case .oneTime:
            return incomeStore.hasSpends || hasPlans ? journal.header : nil
        case .goals:
            return goals.hasActiveGoals ? goals.header : nil
        }
    }
    
    var pausedText: String? {
        guard segment == .recurring else { return nil }
        
        let count = planStore.plans.filter(\.isArchived).count
        return count > 0 ? L10n("\(count) Payments.paused") : nil
    }
    
    var firstPausedID: UUID? {
        pausedItems.first?.id
    }
    
    var hasSearch: Bool {
        switch segment {
        case .recurring: hasPlans
        case .oneTime: journal.hasSpends
        case .goals: false
        }
    }
    
    var journalQuery: String {
        segment == .oneTime ? search.query : ""
    }
    
    var hasNoResults: Bool {
        search.hasQuery && shown(planStore.plans).isEmpty
    }
    
    var title: String {
        RootTab.income.title
    }
    
    var addTitle: String {
        segment.addTitle
    }
    
    var expectedTitle: String {
        L10n("Income.expected")
    }
    
    var laterTitle: String {
        L10n("Income.later")
    }
    
    var pausedTitle: String {
        L10n("Inactive.title")
    }
    
    var markTitle: String {
        L10n("Income.mark")
    }
    
    var receiptTitle: String {
        L10n("Income.receipt")
    }
    
    var skipTitle: String {
        L10n("Income.skip")
    }
    
    var planTitle: String {
        L10n("Income.Plan.title")
    }
    
    var costHint: String {
        L10n("Ledger.period.hint")
    }
    
    var emptyTitle: String {
        L10n("Income.Plans.Empty.title")
    }
    
    var emptyMessage: String {
        L10n("Income.Plans.Empty.message")
    }
    
    var noResultsMessage: String {
        L10n("Payments.Search.empty")
    }
    
    var pausedHint: String {
        L10n("Income.Plans.paused.hint")
    }
    
    private var today = AppDependencies.now
    
    private var activePlans: [IncomePlan] {
        planStore.plans.filter { !$0.isArchived }
    }
    
    private var group: ShareGroup {
        let plans = activePlans
        let period = self.period
        let key: [AnyHashable] = [
            plans, categoryStore.categories, period, today,
            currency.baseCode, currency.rates, LanguageManager.shared.locale
        ]
        
        return shareCache.value(for: key) {
            shareFactory.plans(plans, period: period, today: today)
        }
    }
    
    private var focusedShare: CostShare? {
        search.isActive ? nil : group.share(id: focus.id)
    }
    
    private var shownSummary: CostSummary {
        guard focusedShare != nil else { return group.summary }
        return totals.summary(of: shown(activePlans), period: period, today: today, convert: currency.conversion)
    }
    
    private var money: MoneyFormatter {
        Formatters.current.money
    }
    
    let journal = SpendJournalViewModel(kind: .income)
    let goals = GoalListViewModel()
    let planActions = IncomePlanActions()
    let search = SearchState()
    let focus = ShareFocus()
    let titles = CommonTitles()
    let router = AppRouter.shared
    
    private let planStore = IncomePlanStore.shared
    private let incomeStore = SpendStore.incomes
    private let categoryStore = CategoryStore.shared
    private let currency = CurrencyManager.shared
    private let costSettings = CostSettings.shared
    private let schedule = IncomeScheduleCalculator()
    private let factory = IncomeItemFactory()
    private let totals = TotalsCalculator()
    private let shareFactory = ShareGroupFactory()
    private let shareCache = KeyedCache<ShareGroup>()
    
    // MARK: - Actions
    
    func add() {
        router.add(segment)
    }
    
    func addPlan() {
        router.addIncomePlan()
    }
    
    func showCalculation() {
        isShowingCalculation = true
    }
    
    func segmentChanged() {
        clearFocus()
        
        guard !hasSearch else { return }
        
        search.reset()
    }
    
    func refreshToday() {
        today = AppDependencies.now
        journal.refreshToday()
        goals.refreshToday()
    }
    
    // MARK: - Focus
    
    func clearFocus() {
        focus.clear()
        journal.focus.clear()
        goals.focus.clear()
    }
    
    func keepFocus() {
        focus.keep(in: shares)
        journal.focus.keep(in: journal.shares)
        goals.keepFocus()
    }
    
    func revealLastAddedPlan() {
        guard let plan = planStore.lastAdded, !plan.isArchived else { return }
        focus.reveal(shareFactory.categoryID(of: plan), in: group)
    }
    
    func revealPaused() -> UUID? {
        focus.clear()
        return firstPausedID
    }
    
    // MARK: - Plans
    
    func periodTitle(of period: CostPeriod) -> String {
        CostMode.timeAdjusted.title(for: period)
    }
    
    func laterItems(after expected: [ExpectedItem]) -> [IncomePlanItem] {
        let expectedIDs = Set(expected.map(\.expectation.plan.id))
        let plans = shown(activePlans).filter { !expectedIDs.contains($0.id) }
        let dates = Dictionary(uniqueKeysWithValues: plans.map { ($0.id, nextDate(of: $0) ?? .distantFuture) })
        
        let sorted = plans.sorted { first, second in
            let firstDate = dates[first.id, default: .distantFuture]
            let secondDate = dates[second.id, default: .distantFuture]
            guard firstDate == secondDate else { return firstDate < secondDate }
            return first.name.localizedStandardCompare(second.name) == .orderedAscending
        }
        
        return items(of: sorted)
    }
    
    func receive(_ item: ExpectedItem) {
        planActions.receive(item.expectation)
    }
    
    func openReceipt(_ item: ExpectedItem) {
        planActions.openReceipt(item.expectation)
    }
    
    func skip(_ item: ExpectedItem) {
        planActions.skip(item.expectation)
    }
    
    func showPlan(of item: ExpectedItem) {
        planActions.show(planStore.plan(id: item.expectation.plan.id) ?? item.expectation.plan)
    }
    
    // MARK: - Helpers
    
    private func nextDate(of plan: IncomePlan) -> Date? {
        schedule.nextDate(of: plan, received: incomeStore.spends(ofPlan: plan.id), today: today)
    }
    
    private func items(of plans: [IncomePlan]) -> [IncomePlanItem] {
        let today = self.today
        let group = self.group
        return plans.map { factory.item(for: $0, received: incomeStore.spends(ofPlan: $0.id), today: today, shares: group) }
    }
    
    private func shown(_ plans: [IncomePlan]) -> [IncomePlan] {
        let matching = plans.filter { search.matches($0.name, $0.note) }
        return group.filtered(matching, by: focusedShare) { shareFactory.categoryID(of: $0) }
    }
}
