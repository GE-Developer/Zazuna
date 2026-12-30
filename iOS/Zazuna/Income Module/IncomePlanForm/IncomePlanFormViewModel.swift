//
//  IncomePlanFormViewModel.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class IncomePlanFormViewModel {
    var plan: IncomePlan
    var amount: AmountInput
    var split: GoalSplitDraft
    var isShowingCategories = false
    
    var title: String {
        isNew ? L10n("Income.Plan.new") : L10n("Income.Plan.title")
    }
    
    var hasChanges: Bool {
        plan != initialPlan || amount.hasChanges || split.hasChanges
    }
    
    var isDeleted: Bool {
        !isNew && store.plan(id: plan.id) == nil
    }
    
    var canSave: Bool {
        !trimmedName.isEmpty && !isSplitOver
    }
    
    var splitGoals: [Goal] {
        choices.goals(keeping: split)
    }
    
    var isSplitShown: Bool {
        !splitGoals.isEmpty
    }
    
    var isSplitOver: Bool {
        (splitFree ?? 0) < 0
    }
    
    var splitHint: String? {
        choices.hint(free: splitFree, draft: split, code: plan.currencyCode)
    }
    
    var categories: [PaymentCategory] {
        recency.ordered(categoryStore.categories(of: .income))
    }
    
    var splitTexts: [String] {
        split.texts
    }
    
    var firstDateTitle: String {
        L10n("Income.Plan.firstDate")
    }
    
    var deleteTitle: String {
        L10n("Income.Plan.delete")
    }
    
    private var trimmedName: String {
        plan.name.trimmingCharacters(in: .whitespacesAndNewlines)
    }
    
    private var splitFree: Decimal? {
        amount.value.flatMap { $0 > 0 ? $0 - split.allocated : nil }
    }
    
    private var editedPlan: IncomePlan {
        var edited = plan
        edited.name = trimmedName
        edited.note = plan.note.trimmingCharacters(in: .whitespacesAndNewlines)
        edited.amount = amount.value.flatMap { $0 > 0 ? $0 : nil }
        edited.firstDate = Calendar.zazuna.startOfDay(for: plan.firstDate)
        edited.goalSplits = choices.rule(split, keeping: plan.goalSplits)
        return edited
    }
    
    let actions = IncomePlanActions()
    let titles = CommonTitles()
    let isNew: Bool
    let hints: AIMarkHints
    
    private let initialPlan: IncomePlan
    private let recency: CategoryRecency
    private let store = IncomePlanStore.shared
    private let categoryStore = CategoryStore.shared
    private let haptics = HapticsManager.shared
    private let choices = GoalSplitChoices()
    
    init(plan: IncomePlan, marks: Set<AIField> = []) {
        self.plan = plan
        hints = AIMarkHints(marks: marks)
        initialPlan = plan
        recency = CategoryRecency(uses: IncomePlanStore.shared.plans.map { ($0.categoryID, $0.createdAt) })
        isNew = store.plan(id: plan.id) == nil
        amount = AmountInput(plan.amount)
        split = GoalSplitDraft(GoalSplitChoices().planShares(plan.goalSplits))
    }
    
    func selectionChanged() {
        haptics.play(.selection)
    }
    
    func requestDelete() {
        actions.requestDelete(initialPlan)
    }
    
    func selectGoal(_ goal: Goal) {
        split.toggle(goal.id)
        rebalanceSplit()
        haptics.play(.selection)
    }
    
    func rebalanceSplit() {
        guard let total = amount.value, total > 0 else { return }
        
        let goals = splitGoals
        split.rebalance(total: total, reserved: 0, code: plan.currencyCode) { id, free in
            goals.first { $0.id == id }.map { choices.suggestion(for: $0, free: free, code: plan.currencyCode) } ?? free
        }
    }
    
    func save() -> Bool {
        canSave && actions.save(editedPlan)
    }
}
