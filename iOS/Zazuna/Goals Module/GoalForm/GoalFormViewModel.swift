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
        factory.item(for: editedGoal, moves: previewMoves, today: .now)
    }
    
    var color: ShareColor {
        store.color(of: goal.id)
    }
    
    var canSave: Bool {
        !editedGoal.name.isEmpty
    }
    
    var nameHint: String? {
        editedGoal.name.isEmpty ? L10n("Goals.name.hint") : nil
    }
    
    var targetHint: String? {
        editedGoal.target == nil ? L10n("Goals.target.hint") : nil
    }
    
    var deadlineSummary: String? {
        guard let deadline = editedGoal.deadline else { return nil }
        
        let months = L10n("\(calculator.monthCount(until: deadline, today: .now)) Goals.months")
        guard let monthly = previewItem.monthlyNeed else { return months }
        return months + "\n" + factory.monthlyText(monthly, code: goal.currencyCode)
    }
    
    var earliestDeadline: Date {
        let today = Calendar.zazuna.startOfDay(for: .now)
        return min(initialGoal.deadline ?? today, today)
    }
    
    var unnamedTitle: String {
        L10n("Goals.unnamed")
    }
    
    var iconTitle: String {
        L10n("PaymentForm.icon")
    }
    
    var targetTitle: String {
        L10n("Goals.target")
    }
    
    var initialTitle: String {
        L10n("Goals.initial")
    }
    
    var initialHint: String {
        L10n("Goals.initial.hint")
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
        !isNew || store.canAdd(isPremium: purchases.isPremium)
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
        return calendar.date(byAdding: .year, value: 1, to: calendar.startOfDay(for: .now)) ?? .now
    }
    
    let actions = GoalActions()
    let titles = FormTitles()
    let isNew: Bool
    
    private let initialGoal: Goal
    private let store = GoalStore.shared
    private let moveStore = GoalMoveStore.shared
    private let purchases = PurchaseManager.shared
    private let haptics = HapticsManager.shared
    private let factory = GoalItemFactory()
    private let calculator = GoalCalculator()
    
    init(goal: Goal) {
        self.goal = goal
        initialGoal = goal
        isNew = GoalStore.shared.goal(id: goal.id) == nil && !GoalStore.shared.lockedGoals.contains { $0.id == goal.id }
        target = AmountInput(goal.target)
        initial = AmountInput(nil)
    }
    
    func selectionChanged() {
        haptics.selectionChanged()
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
