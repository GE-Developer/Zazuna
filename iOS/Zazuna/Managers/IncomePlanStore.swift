//
//  IncomePlanStore.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class IncomePlanStore {
    private(set) var plans: [IncomePlan] = []
    private(set) var lastAdded: IncomePlan?
    
    private var nextSortOrder: Int {
        (plans.map(\.sortOrder).max() ?? -1) + 1
    }
    
    static let shared = IncomePlanStore()
    
    private let stack: CoreDataStack
    private let incomes: SpendStore
    
    init(stack: CoreDataStack = .shared, incomes: SpendStore = .incomes) {
        self.stack = stack
        self.incomes = incomes
        try? reload()
        stack.observeChanges { [weak self] in self?.refresh() }
    }
    
    func plan(id: UUID?) -> IncomePlan? {
        plans.first { $0.id == id }
    }
    
    func save(_ plan: IncomePlan) throws {
        let category = try plan.categoryID.flatMap { try stack.first(CategoryEntity.self, id: $0) }
        let existing = try stack.first(IncomePlanEntity.self, id: plan.id)
        let entity = existing ?? IncomePlanEntity(context: stack.context)
        var plan = plan
        
        if existing == nil {
            plan.sortOrder = nextSortOrder
        }
        
        entity.update(from: plan, category: category)
        try stack.save()
        try reload()
        
        if existing == nil {
            lastAdded = plan
        }
    }
    
    func delete(_ plan: IncomePlan) throws {
        guard let entity = try stack.first(IncomePlanEntity.self, id: plan.id) else { return }
        
        stack.context.delete(entity)
        try stack.save()
        try reload()
        incomes.refresh()
    }
    
    func refresh() {
        try? reload()
    }
    
    private func reload() throws {
        plans = try stack
            .fetch(IncomePlanEntity.self, sortedBy: [
                NSSortDescriptor(key: #keyPath(IncomePlanEntity.sortOrder), ascending: true),
                NSSortDescriptor(key: #keyPath(IncomePlanEntity.createdAt), ascending: true)
            ])
            .compactMap(\.plan)
    }
}
