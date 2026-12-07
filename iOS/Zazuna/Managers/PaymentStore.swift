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
    private let editor = PaymentEditor()
    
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
        let previous = existing?.payment
        let entity = existing ?? PaymentEntity(context: stack.context)
        
        entity.update(from: payment, category: category)
        
        if existing == nil {
            entity.sortOrder = Int32(nextSortOrder)
            reconcile(entity, to: payment.paidAmounts)
        } else if let previous, let carried = editor.paidAmounts(previous.paidAmounts, after: previous, becomes: payment) {
            reconcile(entity, to: carried)
        }
        
        try stack.save()
        try reload()
        
        if existing == nil {
            lastAdded = payment
        }
    }
    
    func setPaidAmount(_ amount: Decimal?, on date: Date, of id: UUID) throws {
        guard
            payment(id: id) != nil,
            let entity = try stack.first(PaymentEntity.self, id: id),
            let currencyCode = entity.currencyCode
        else { throw StoreFailure.unavailable }
        
        let day = Calendar.zazuna.dayString(from: date)
        let chargeID = UUID.charge(payment: id, day: day)
        let charge = entity.chargeEntities.first { $0.id == chargeID }
        
        if let amount {
            update(charge ?? newCharge(of: entity, id: id, day: day), amount: amount, currencyCode: currencyCode)
        } else if let charge {
            stack.context.delete(charge)
        }
        
        try stack.save()
        try reload()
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
        charge.createdAt = .now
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
    }
}
