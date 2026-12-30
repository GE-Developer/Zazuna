//
//  GoalStore.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class GoalStore {
    var goals: [Goal] {
        activeGoals + completedGoals
    }
    
    var activeGoals: [Goal] {
        PremiumRules.available(stored.filter { !$0.isCompleted }, limit: PremiumRules.freeGoals, isPremium: purchases.isPremium)
    }
    
    var completedGoals: [Goal] {
        stored.filter(\.isCompleted)
    }
    
    var lockedGoals: [Goal] {
        Array(stored.filter { !$0.isCompleted }.dropFirst(activeGoals.count))
    }
    
    var hasGoals: Bool {
        !stored.isEmpty
    }
    
    var canAdd: Bool {
        PremiumRules.canAddGoal(to: activeGoals.count, isPremium: purchases.isPremium)
    }
    
    private(set) var lastAdded: Goal?
    private(set) var revision = 0
    
    private var stored: [Goal] = []
    
    private let stack: CoreDataStack
    private let purchases: PurchaseManager
    
    init(stack: CoreDataStack = .shared, purchases: PurchaseManager = .shared) {
        self.stack = stack
        self.purchases = purchases
        refresh()
        stack.observeChanges { [weak self] in self?.refresh() }
    }
    
    func goal(id: UUID?) -> Goal? {
        guard let id else { return nil }
        return goals.first { $0.id == id }
    }
    
    func color(of id: UUID) -> ShareColor {
        .goal(stored.firstIndex { $0.id == id } ?? stored.count)
    }
    
    func save(_ goal: Goal, initial move: GoalMove? = nil) throws {
        let existing = try stack.first(GoalEntity.self, id: goal.id)
        let entity = existing ?? GoalEntity(context: stack.context)
        
        entity.update(from: goal)
        
        if let move {
            GoalMoveEntity(context: stack.context).update(from: move, goal: entity)
        }
        
        try stack.save()
        try reload()
        
        if existing == nil {
            lastAdded = goal
        }
    }
    
    func setCompleted(_ goal: Goal, at date: Date?) throws {
        var goal = self.goal(id: goal.id) ?? goal
        goal.completedAt = date
        try save(goal)
    }
    
    func delete(_ goal: Goal) throws {
        guard try stack.delete(GoalEntity.self, id: goal.id) else { return }
        try reload()
    }
    
    func refresh() {
        Log.store.attempt("Goals not loaded") { try reload() }
    }
    
    private func reload() throws {
        stored = try stack
            .fetch(GoalEntity.self, sortedBy: #keyPath(GoalEntity.createdAt))
            .compactMap(\.goal)
        revision += 1
    }
}

// MARK: - Shared
extension GoalStore {
    static var shared: GoalStore {
        AppDependencies.scoped?.goals ?? live
    }
    
    private static let live = GoalStore()
}
