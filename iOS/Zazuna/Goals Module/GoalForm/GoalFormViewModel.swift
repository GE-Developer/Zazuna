//
//  GoalFormViewModel.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class GoalFormViewModel {
    var goal: Goal
    var target: AmountInput
    var initial: AmountInput
    var paywall: PaywallReason?
    
    var hasDeadline: Bool {
        get { goal.deadline != nil }
        set { goal.deadline = newValue ? goal.deadline ?? defaultDeadline : nil }
    }
    
    var deadline: Date {
        get { goal.deadline ?? defaultDeadline }
        set { goal.deadline = Calendar.zazuna.startOfDay(for: newValue) }
    }
    
    var title: String {
        isNew ? L10n("Goals.new") : L10n("Goals.edit")
    }
    
    var hasChanges: Bool {
        goal != initialGoal || target.hasChanges || initial.hasChanges
    }
    
    var isDeleted: Bool {
        !isNew && store.goal(id: goal.id) == nil
    }
    
    var previewItem: GoalItem {
        factory.item(for: editedGoal, moves: previewMoves, today: AppDependencies.now)
    }
    
    var color: ShareColor {
        store.color(of: goal.id)
    }
    
    var canSave: Bool {
        !editedGoal.name.isEmpty
    }
    
    var deadlineSummary: String? {
        guard let deadline = editedGoal.deadline else { return nil }
        
        let months = Calendar.zazuna.monthCount(until: deadline, today: AppDependencies.now)
        return pace.summary(months: months, monthly: previewItem.monthlyNeed, code: goal.currencyCode)
    }
    
    var earliestDeadline: Date {
        let today = Calendar.zazuna.startOfDay(for: AppDependencies.now)
        return min(initialGoal.deadline ?? today, today)
    }
    
    var targetTitle: String {
        L10n("Goals.target")
    }
    
    var initialTitle: String {
        L10n("Goals.initial")
    }
    
    var deadlineTitle: String {
        L10n("Goals.deadline")
    }
    
    var deadlineDateTitle: String {
        L10n("Goals.deadline.date")
    }
    
    var deleteTitle: String {
        L10n("Goals.delete")
    }
    
    private var canAdd: Bool {
        !isNew || store.canAdd
    }
    
    private var editedGoal: Goal {
        var edited = goal
        edited.name = goal.name.trimmingCharacters(in: .whitespacesAndNewlines)
        edited.note = goal.note.trimmingCharacters(in: .whitespacesAndNewlines)
        edited.target = target.value.flatMap { $0 > 0 ? $0 : nil }
        return edited
    }
    
    private var initialMove: GoalMove? {
        guard isNew, let amount = initial.value, amount > 0 else { return nil }
        
        return GoalMove(
            goalID: goal.id,
            amount: amount,
            currencyCode: goal.currencyCode,
            goalAmount: amount,
            goalCode: goal.currencyCode
        )
    }
    
    private var previewMoves: [GoalMove] {
        isNew ? [initialMove].compactMap(\.self) : moveStore.moves(of: goal.id)
    }
    
    private var defaultDeadline: Date {
        let calendar = Calendar.zazuna
        let now = AppDependencies.now
        return calendar.date(byAdding: .year, value: 1, to: calendar.startOfDay(for: now)) ?? now
    }
    
    let actions = GoalActions()
    let titles = CommonTitles()
    let isNew: Bool
    let hints: AIMarkHints
    
    private let initialGoal: Goal
    private let store = GoalStore.shared
    private let moveStore = GoalMoveStore.shared
    private let haptics = HapticsManager.shared
    private let factory = GoalItemFactory()
    private let pace = PaceFormatter()
    
    init(goal: Goal, saved: Decimal? = nil, marks: Set<AIField> = []) {
        self.goal = goal
        hints = AIMarkHints(marks: marks)
        initialGoal = goal
        isNew = GoalStore.shared.goal(id: goal.id) == nil && !GoalStore.shared.lockedGoals.contains { $0.id == goal.id }
        target = AmountInput(goal.target)
        initial = AmountInput(isNew ? saved : nil)
    }
    
    func selectionChanged() {
        haptics.play(.selection)
    }
    
    func requestDelete() {
        actions.requestDelete(initialGoal)
    }
    
    func save() -> Bool {
        guard canSave else { return false }
        
        guard canAdd else {
            paywall = .goalLimit
            return false
        }
        
        return actions.save(editedGoal, initial: initialMove)
    }
}
