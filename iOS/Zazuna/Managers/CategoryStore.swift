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
    
    static let shared = CategoryStore()
    
    private let stack: CoreDataStack
    
    init(stack: CoreDataStack = .shared) {
        self.stack = stack
        try? reload()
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
        for (order, id) in ids.enumerated() {
            try stack.first(CategoryEntity.self, id: id)?.sortOrder = Int32(order)
        }
        
        try stack.save()
        try reload()
    }
    
    func save(_ category: PaymentCategory) throws {
        let entity = try stack.first(CategoryEntity.self, id: category.id) ?? CategoryEntity(context: stack.context)
        
        entity.update(from: category)
        try stack.save()
        try reload()
    }
    
    func delete(_ category: PaymentCategory) throws {
        guard let entity = try stack.first(CategoryEntity.self, id: category.id) else { return }
        
        stack.context.delete(entity)
        try stack.save()
        try reload()
    }
    
    func refresh() {
        try? reload()
    }
    
    private func reload() throws {
        let stored = try stack
            .fetch(CategoryEntity.self, sortedBy: #keyPath(CategoryEntity.sortOrder))
            .compactMap(\.paymentCategory)
        
        categories = PaymentCategory.resolvingColors(CategoryKind.allCases.flatMap { kind in
            stored.filter { $0.kind == kind }
        })
    }
}
