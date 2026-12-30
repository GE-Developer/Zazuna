//
//  GoalActions.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class GoalActions: DeletionActions {
    var goalToShow: Goal?
    
    let changes: ChangeRunner
    let deletion = DeleteRequest<Goal>()
    
    private let store = GoalStore.shared
    private let moves = GoalMoveStore.shared
    private let router = AppRouter.shared
    
    init(changes: ChangeRunner = ChangeRunner()) {
        self.changes = changes
    }
    
    static func restore(_ goal: Goal, in store: GoalStore) {
        Log.store.attempt("Goal not returned") { try store.setCompleted(goal, at: nil) }
    }
    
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
    
    @discardableResult
    func complete(_ goal: Goal) -> Bool {
        changes.run(.success) { try store.setCompleted(goal, at: AppDependencies.now) }
    }
    
    @discardableResult
    func restore(_ goal: Goal) -> Bool {
        guard store.canAdd else {
            router.restoreAfterPaywall(goal)
            return false
        }
        
        return changes.run { try store.setCompleted(goal, at: nil) }
    }
    
    @discardableResult
    func delete(_ goal: Goal) -> Bool {
        changes.run { try store.delete(goal) }
    }
}
