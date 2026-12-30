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
    
    var canAdd: Bool {
        PremiumRules.canAddPayment(to: payments.count, isPremium: purchases.isPremium)
    }
    
    private(set) var lastAdded: Payment?
    private(set) var revision = 0
    
    private var stored: [Payment] = []
    
    private var nextSortOrder: Int {
        (stored.map(\.sortOrder).max() ?? -1) + 1
    }
    
    private let stack: CoreDataStack
    private let purchases: PurchaseManager
    private let editor = PaymentEditor()
    private let chunkSize = 50
    
    init(stack: CoreDataStack = .shared, purchases: PurchaseManager = .shared) {
        self.stack = stack
        self.purchases = purchases
        refresh()
        stack.observeChanges { [weak self] in self?.refresh() }
    }
    
    func payment(id: UUID) -> Payment? {
        payments.first { $0.id == id }
    }
    
    func payments(ids: [UUID]) -> [Payment] {
        let wanted = Set(ids)
        return stored.filter { wanted.contains($0.id) }
    }
    
    func opened(byDeleting deleted: [Payment]) -> [Payment] {
        guard purchases.isResolved else { return [] }
        
        let open = payments
        let gone = Set(deleted.map { $0.id })
        let rest = stored.filter { !gone.contains($0.id) }
        return PremiumRules.available(rest, limit: PremiumRules.freePayments, isPremium: purchases.isPremium)
            .filter { candidate in !open.contains { $0.id == candidate.id } }
    }
    
    func save(_ payment: Payment) throws {
        let category = try payment.categoryID.flatMap { try stack.first(CategoryEntity.self, id: $0) }
        let existing = try stack.first(PaymentEntity.self, id: payment.id)
        
        if let existing {
            update(existing, to: payment, category: category)
        } else {
            add(payment, category: category, sortOrder: nextSortOrder)
        }
        
        try stack.save()
        try reload()
        
        if existing == nil {
            lastAdded = payment
        }
    }
    
    func insert(_ payments: [Payment]) throws -> [UUID] {
        guard !payments.isEmpty else { return [] }
        
        let firstOrder = nextSortOrder
        var taken = Set(stored.map(\.id))
        var inserted: [UUID] = []
        
        try stack.save {
            for payment in payments where !taken.contains(payment.id) {
                let category = try payment.categoryID.flatMap { try stack.first(CategoryEntity.self, id: $0) }
                add(payment, category: category, sortOrder: firstOrder + inserted.count)
                taken.insert(payment.id)
                inserted.append(payment.id)
            }
        }
        
        try reload()
        return inserted
    }
    
    func update(ids: [UUID], _ change: (Payment) -> Payment) async throws {
        guard !ids.isEmpty else { return }
        defer { refresh() }
        
        try await stack.saveInChunks(ids, size: chunkSize) { chunk in
            try stack.save {
                for id in chunk {
                    guard let entity = try stack.first(PaymentEntity.self, id: id), let payment = entity.payment.map({ change($0) }) else { continue }
                    let category = try payment.categoryID.flatMap { try stack.first(CategoryEntity.self, id: $0) }
                    update(entity, to: payment, category: category)
                }
            }
        }
    }
    
    func setPaidAmount(_ amount: Decimal, on date: Date, of id: UUID) throws {
        guard
            payment(id: id) != nil,
            let entity = try stack.first(PaymentEntity.self, id: id),
            let currencyCode = entity.currencyCode
        else { throw StoreFailure.unavailable }
        
        let day = Calendar.zazuna.dayString(from: date)
        let chargeID = UUID.charge(payment: id, day: day)
        let charge = entity.chargeEntities.first { $0.id == chargeID }
        
        update(charge ?? newCharge(of: entity, id: id, day: day), amount: amount, currencyCode: currencyCode)
        try stack.save()
        try reload()
    }
    
    func delete(_ payment: Payment, attaching extra: () throws -> Void) throws {
        guard try stack.first(PaymentEntity.self, id: payment.id) != nil else { return }
        try delete([payment], attaching: extra)
    }
    
    func delete(_ payments: [Payment], attaching extra: () throws -> Void) throws {
        try stack.save {
            for payment in payments {
                if let entity = try stack.first(PaymentEntity.self, id: payment.id) {
                    stack.context.delete(entity)
                }
            }
            try extra()
        }
        
        try reload()
    }
    
    func reorder(_ ids: [UUID]) throws {
        let lockedIDs = lockedPayments
            .sorted { $0.sortOrder < $1.sortOrder }
            .map(\.id)
        
        try stack.save {
            for (order, id) in (ids + lockedIDs).enumerated() {
                try stack.first(PaymentEntity.self, id: id)?.sortOrder = Int32(order)
            }
        }
        
        try reload()
    }
    
    func refresh() {
        Log.store.attempt("Payments not loaded") { try reload() }
    }
    
    private func add(_ payment: Payment, category: CategoryEntity?, sortOrder: Int) {
        let entity = PaymentEntity(context: stack.context)
        entity.update(from: payment, category: category)
        entity.sortOrder = Int32(sortOrder)
        reconcile(entity, to: payment.paidAmounts)
    }
    
    private func update(_ entity: PaymentEntity, to payment: Payment, category: CategoryEntity?) {
        let previous = entity.payment
        entity.update(from: payment, category: category)
        
        if let previous, let carried = editor.paidAmounts(previous.paidAmounts, after: previous, becomes: payment) {
            reconcile(entity, to: carried)
        }
    }
    
    private func reconcile(_ entity: PaymentEntity, to amounts: [String: Decimal]) {
        guard let paymentID = entity.id, let currencyCode = entity.currencyCode else { return }
        var kept: [String: PaymentChargeEntity] = [:]
        
        for charge in entity.chargeEntities {
            if let day = charge.billDay, amounts[day] != nil, kept[day] == nil {
                kept[day] = charge
            } else if charge.id != charge.billDay.flatMap({ kept[$0]?.id }) {
                stack.context.delete(charge)
            }
        }
        
        for (day, amount) in amounts {
            update(kept[day] ?? newCharge(of: entity, id: paymentID, day: day), amount: amount, currencyCode: currencyCode)
        }
    }
    
    private func update(_ charge: PaymentChargeEntity, amount: Decimal, currencyCode: String) {
        if charge.amount as Decimal? != amount {
            charge.amount = amount as NSDecimalNumber
        }
        
        if charge.currencyCode != currencyCode {
            charge.currencyCode = currencyCode
        }
    }
    
    private func newCharge(of entity: PaymentEntity, id: UUID, day: String) -> PaymentChargeEntity {
        let charge = PaymentChargeEntity(context: stack.context)
        charge.id = .charge(payment: id, day: day)
        charge.billDay = day
        charge.createdAt = AppDependencies.now
        charge.payment = entity
        return charge
    }
    
    private func reload() throws {
        stored = try stack
            .fetch(
                PaymentEntity.self,
                sortedBy: [NSSortDescriptor(key: #keyPath(PaymentEntity.createdAt), ascending: true)],
                prefetching: [#keyPath(PaymentEntity.charges), #keyPath(PaymentEntity.category)]
            )
            .compactMap(\.payment)
        revision += 1
    }
}

// MARK: - Shared
extension PaymentStore {
    static var shared: PaymentStore {
        AppDependencies.scoped?.payments ?? live
    }
    
    private static let live = PaymentStore()
}
