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
    private(set) var revision = 0
    
    private var nextSortOrder: Int {
        (plans.map(\.sortOrder).max() ?? -1) + 1
    }
    
    private let stack: CoreDataStack
    private let incomes: SpendStore
    
    init(stack: CoreDataStack = .shared, incomes: SpendStore = .incomes) {
        self.stack = stack
        self.incomes = incomes
        refresh()
        stack.observeChanges { [weak self] in self?.refresh() }
    }
    
    func plan(id: UUID?) -> IncomePlan? {
        plans.first { $0.id == id }
    }
    
    func save(_ plan: IncomePlan) throws {
        try save(plan) {}
    }
    
    func save(_ plan: IncomePlan, attaching extra: () throws -> Void) throws {
        let category = try plan.categoryID.flatMap { try stack.first(CategoryEntity.self, id: $0) }
        let existing = try stack.first(IncomePlanEntity.self, id: plan.id)
        var plan = plan
        
        if existing == nil {
            plan.sortOrder = nextSortOrder
        }
        
        try stack.save {
            let entity = existing ?? IncomePlanEntity(context: stack.context)
            entity.update(from: plan, category: category)
            try extra()
        }
        
        try reload()
        
        if existing == nil {
            lastAdded = plan
        }
    }
    
    func update(_ plan: IncomePlan) throws {
        guard try stack.first(IncomePlanEntity.self, id: plan.id) != nil else { return }
        try save(plan)
    }
    
    func delete(_ plan: IncomePlan) throws {
        guard let entity = try stack.first(IncomePlanEntity.self, id: plan.id) else { return }
        
        for receipt in entity.incomeEntities where receipt.keptPlanDay != receipt.planDay {
            receipt.keptPlanDay = receipt.planDay
        }
        
        stack.context.delete(entity)
        try stack.save()
        try reload()
        incomes.refresh()
    }
    
    func refresh() {
        Log.store.attempt("Income plans not loaded") { try reload() }
    }
    
    private func reload() throws {
        plans = try stack
            .fetch(IncomePlanEntity.self, sortedBy: [
                NSSortDescriptor(key: #keyPath(IncomePlanEntity.sortOrder), ascending: true),
                NSSortDescriptor(key: #keyPath(IncomePlanEntity.createdAt), ascending: true)
            ])
            .compactMap(\.plan)
        revision += 1
    }
}

// MARK: - Shared
extension IncomePlanStore {
    static var shared: IncomePlanStore {
        AppDependencies.scoped?.plans ?? live
    }
    
    private static let live = IncomePlanStore()
}
