//
//  CategoryStore.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class CategoryStore {
    private(set) var categories: [PaymentCategory] = []
    private(set) var revision = 0
    
    private let stack: CoreDataStack
    private let chunkSize = 100
    
    init(stack: CoreDataStack = .shared) {
        self.stack = stack
        refresh()
        stack.observeChanges { [weak self] in self?.refresh() }
    }
    
    func category(id: UUID?) -> PaymentCategory? {
        categories.first { $0.id == id }
    }
    
    func category(of payment: Payment) -> PaymentCategory? {
        categories.category(id: payment.categoryID, kind: CategoryKind(payment.kind))
    }
    
    func category(of plan: IncomePlan) -> PaymentCategory? {
        categories.category(id: plan.categoryID, kind: .income)
    }
    
    func categories(of kind: CategoryKind) -> [PaymentCategory] {
        categories.filter { $0.kind == kind }
    }
    
    func category(for preset: DefaultCategory) -> PaymentCategory? {
        categories.first { $0.preset == preset }
    }
    
    @discardableResult
    func add(name: String, kind: CategoryKind) throws -> UUID {
        let ofKind = categories(of: kind)
        let lastOrder = ofKind.last?.sortOrder ?? -1
        let slot = PaymentCategory.nextSlot(for: kind, taken: ofKind.map(\.colorIndex))
        let category = PaymentCategory(customName: name, kind: kind, sortOrder: lastOrder + 1, colorSlot: slot)
        try save(category)
        return category.id
    }
    
    func reorder(_ ids: [UUID]) throws {
        try stack.save {
            for (order, id) in ids.enumerated() {
                try stack.first(CategoryEntity.self, id: id)?.sortOrder = Int32(order)
            }
        }
        
        try reload()
    }
    
    func save(_ category: PaymentCategory) throws {
        let entity = try stack.first(CategoryEntity.self, id: category.id) ?? CategoryEntity(context: stack.context)
        
        entity.update(from: category)
        try stack.save()
        try reload()
    }
    
    func delete(_ category: PaymentCategory) async throws {
        let categoryID = category.id as NSUUID
        let spendIDs: [UUID] = try stack.distinctValues(of: "id", in: SpendEntity.self, predicate: NSPredicate(format: "category.id == %@", categoryID))
        
        try await stack.saveInChunks(spendIDs, size: chunkSize) { chunk in
            try stack.save {
                let predicate = NSPredicate(format: "category.id == %@ AND id IN %@", categoryID, chunk.map { $0 as NSUUID })
                try stack.fetch(SpendEntity.self, predicate: predicate, sortedBy: []).forEach { $0.category = nil }
            }
        }
        
        guard try stack.delete(CategoryEntity.self, id: category.id) else { return }
        try reload()
    }
    
    func refresh() {
        Log.store.attempt("Categories not loaded") { try reload() }
    }
    
    private func reload() throws {
        let stored = try stack
            .fetch(CategoryEntity.self, sortedBy: #keyPath(CategoryEntity.sortOrder))
            .compactMap(\.paymentCategory)
        
        categories = CategoryKind.allCases.flatMap { kind in
            stored.filter { $0.kind == kind }
        }
        revision += 1
    }
}

// MARK: - Shared
extension CategoryStore {
    static var shared: CategoryStore {
        AppDependencies.scoped?.categories ?? live
    }
    
    private static let live = CategoryStore()
}
