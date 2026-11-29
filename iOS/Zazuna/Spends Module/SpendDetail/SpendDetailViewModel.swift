//
//  SpendDetailViewModel.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class SpendDetailViewModel {
    var revision: Int {
        store.revision
    }
    
    var title: String {
        hasNote ? spend.note : categoryText
    }
    
    var hasNote: Bool {
        !spend.note.isEmpty
    }
    
    var dayText: String {
        dates.dayTitle(spend.day, today: today)
    }
    
    var category: PaymentCategory? {
        item.category
    }
    
    var color: ShareColor {
        item.color
    }
    
    var amount: MoneyStrings {
        item.amount
    }
    
    var convertedText: String? {
        item.convertedText
    }
    
    var categoryText: String {
        item.category?.title ?? L10n("Payments.Section.noCategory")
    }
    
    var currencyText: String {
        spend.currencyCode
    }
    
    var plan: IncomePlan? {
        planStore.plan(id: spend.planID)
    }
    
    var planTitle: String {
        L10n("Income.Plan.row")
    }
    
    var amountTitle: String {
        L10n("Spends.amount")
    }
    
    var canRepeat: Bool {
        spend.planID == nil
    }
    
    var repeatTitle: String {
        L10n("Spends.repeat")
    }
    
    var goalParts: [GoalPartItem] {
        guard spend.kind == .income else { return [] }
        
        let parts = Dictionary(grouping: goalMoves.openParts(ofIncome: spend.id), by: \.goalID)
        return goalStore.goals.compactMap { goal in
            guard let moves = parts[goal.id] else { return nil }
            
            let amount = moves.reduce(0) { $0 + $1.amount }
            return GoalPartItem(goal: goal, amount: Formatters.current.money.trimmedStrings(amount, code: spend.currencyCode))
        }
    }
    
    var goalsTitle: String {
        L10n("Goals.split")
    }
    
    private(set) var spend: Spend
    private(set) var isDeleted = false
    
    private var today = Date.now
    
    private var item: SpendItem {
        factory.item(for: spend)
    }
    
    private var dates: SpendDateFormatter {
        Formatters.current.dates
    }
    
    let actions = SpendActions()
    let titles = DetailTitles()
    
    let planActions = IncomePlanActions()
    let goalActions = GoalActions()
    
    private let store: SpendStore
    private let goalStore = GoalStore.shared
    private let goalMoves = GoalMoveStore.shared
    private let planStore = IncomePlanStore.shared
    private let router = AppRouter.shared
    private let factory = SpendItemFactory()
    
    init(spend: Spend) {
        self.spend = spend
        store = .store(for: spend.kind)
    }
    
    func refreshToday() {
        today = .now
    }
    
    func reload() {
        if let spend = store.spend(id: spend.id) {
            self.spend = spend
        } else {
            isDeleted = true
        }
    }
    
    func edit() {
        router.spendForm = spend
    }
    
    func repeatToday() {
        actions.repeatToday(spend)
    }
    
    func showPlan() {
        plan.map(planActions.show)
    }
    
    func requestDelete() {
        actions.requestDelete(item)
    }
}
