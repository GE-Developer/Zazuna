//
//  GoalActions.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class GoalActions {
    var goalToShow: Goal?
    
    let changes = ChangeRunner()
    let deletion = DeleteRequest<Goal>()
    
    private let store = GoalStore.shared
    private let moves = GoalMoveStore.shared
    private let router = AppRouter.shared
    private let purchases = PurchaseManager.shared
    
    func deleteMessage(for goal: Goal) -> String {
        let count = moves.storedCount(of: goal.id)
        guard count > 0 else { return String(format: L10n("Goals.Delete.message"), goal.name) }
        
        return String(format: L10n("Goals.Delete.moves"), goal.name, L10n("\(count) Goals.moves"))
    }
    
    func save(_ goal: Goal, initial move: GoalMove? = nil) -> Bool {
        changes.run(.success) { try store.save(goal, initial: move) }
    }
    
    func show(_ goal: Goal) {
        goalToShow = goal
    }
    
    func edit(_ goal: Goal) {
        router.editGoal(goal)
    }
    
    func add(_ kind: GoalMoveKind, to goal: Goal) {
        router.addMove(kind, to: goal)
    }
    
    func complete(_ goal: Goal) {
        var goal = store.goal(id: goal.id) ?? goal
        goal.completedAt = .now
        changes.run(.success) { try store.save(goal) }
    }
    
    func restore(_ goal: Goal) {
        guard store.canAdd(isPremium: purchases.isPremium) else {
            router.restoreAfterPaywall(goal)
            return
        }
        
        var goal = store.goal(id: goal.id) ?? goal
        goal.completedAt = nil
        changes.run { try store.save(goal) }
    }
    
    func requestDelete(_ goal: Goal) {
        deletion.request(goal)
    }
    
    func delete(_ goal: Goal) {
        changes.run { try store.delete(goal) }
    }
}
