//
//  PaymentStore.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class PaymentStore {
    var payments: [Payment] {
        PremiumRules.available(stored, limit: PremiumRules.freePayments, isPremium: purchases.isPremium)
    }
    
    var lockedPayments: [Payment] {
        Array(stored.dropFirst(payments.count))
    }
    
    private(set) var lastAdded: Payment?
    
    private var stored: [Payment] = []
    
    private var nextSortOrder: Int {
        (stored.map(\.sortOrder).max() ?? -1) + 1
    }
    
    static let shared = PaymentStore()
    
    private let stack: CoreDataStack
    private let purchases = PurchaseManager.shared
    
    init(stack: CoreDataStack = .shared) {
        self.stack = stack
        try? reload()
        stack.observeChanges { [weak self] in self?.refresh() }
    }
    
    func payment(id: UUID) -> Payment? {
        payments.first { $0.id == id }
    }
    
    func save(_ payment: Payment) throws {
        let category = try payment.categoryID.flatMap { try stack.first(CategoryEntity.self, id: $0) }
        let existing = try stack.first(PaymentEntity.self, id: payment.id)
        let entity = existing ?? PaymentEntity(context: stack.context)
        
        entity.update(from: payment, category: category)
        
        if existing == nil {
            entity.sortOrder = Int32(nextSortOrder)
        }
        
        try stack.save()
        try reload()
        
        if existing == nil {
            lastAdded = payment
        }
    }
    
    func delete(_ payment: Payment) throws {
        guard let entity = try stack.first(PaymentEntity.self, id: payment.id) else { return }
        
        stack.context.delete(entity)
        try stack.save()
        try reload()
    }
    
    func reorder(_ ids: [UUID]) throws {
        let lockedIDs = lockedPayments
            .sorted { $0.sortOrder < $1.sortOrder }
            .map(\.id)
        
        for (order, id) in (ids + lockedIDs).enumerated() {
            try stack.first(PaymentEntity.self, id: id)?.sortOrder = Int32(order)
        }
        
        try stack.save()
        try reload()
    }
    
    func refresh() {
        try? reload()
    }
    
    private func reload() throws {
        stored = try stack
            .fetch(PaymentEntity.self, sortedBy: #keyPath(PaymentEntity.createdAt))
            .compactMap(\.payment)
    }
}
