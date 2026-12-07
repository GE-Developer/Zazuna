//
//  DebtStore.swift
//  Zazuna
//
//  Created by GE-Developer
//

import CoreData

@MainActor
@Observable
final class DebtStore {
    var debts: [Debt] {
        activeDebts + repaidDebts
    }
    
    var activeDebts: [Debt] {
        PremiumRules.available(unpaid, limit: PremiumRules.freeDebts, isPremium: purchases.isPremium)
    }
    
    var repaidDebts: [Debt] {
        stored.filter { calculator.isRepaid($0, repaid: repaid(of: $0.id)) }
    }
    
    var lockedDebts: [Debt] {
        Array(unpaid.dropFirst(activeDebts.count))
    }
    
    var hasDebts: Bool {
        !stored.isEmpty
    }
    
    private(set) var lastAdded: Debt?
    private(set) var revision = 0
    
    private var stored: [Debt] = []
    private var paymentsByDebt: [UUID: [DebtPayment]] = [:]
    
    private var unpaid: [Debt] {
        stored.filter { !calculator.isRepaid($0, repaid: repaid(of: $0.id)) }
    }
    
    private var newestFirst: [NSSortDescriptor] {
        [
            NSSortDescriptor(key: #keyPath(DebtPaymentEntity.day), ascending: false),
            NSSortDescriptor(key: #keyPath(DebtPaymentEntity.createdAt), ascending: false)
        ]
    }
    
    static let shared = DebtStore()
    
    private let stack: CoreDataStack
    private let purchases = PurchaseManager.shared
    private let calculator = DebtCalculator()
    
    init(stack: CoreDataStack = .shared) {
        self.stack = stack
        try? reload()
        stack.observeChanges { [weak self] in self?.refresh() }
    }
    
    func debt(id: UUID?) -> Debt? {
        guard let id else { return nil }
        return debts.first { $0.id == id }
    }
    
    func payments(of debtID: UUID) -> [DebtPayment] {
        guard debt(id: debtID) != nil else { return [] }
        return paymentsByDebt[debtID] ?? []
    }
    
    func payment(id: UUID) -> DebtPayment? {
        for debt in debts {
            if let payment = paymentsByDebt[debt.id]?.first(where: { $0.id == id }) {
                return payment
            }
        }
        
        return nil
    }
    
    func hasPayments(_ debtID: UUID) -> Bool {
        !(paymentsByDebt[debtID] ?? []).isEmpty
    }
    
    func repaid(of debtID: UUID) -> Decimal {
        calculator.repaid(by: paymentsByDebt[debtID] ?? [])
    }
    
    func isRepaid(_ debtID: UUID) -> Bool {
        repaidDebts.contains { $0.id == debtID }
    }
    
    func reopens(_ debt: Debt, repaid: Decimal) -> Bool {
        isRepaid(debt.id) && !calculator.isRepaid(debt, repaid: repaid)
    }
    
    func color(of id: UUID) -> ShareColor {
        .goal(stored.firstIndex { $0.id == id } ?? stored.count)
    }
    
    func canAdd(isPremium: Bool) -> Bool {
        PremiumRules.canAddDebt(to: activeDebts.count, isPremium: isPremium)
    }
    
    func save(_ debt: Debt, initial payment: DebtPayment? = nil) throws {
        let existing = try stack.first(DebtEntity.self, id: debt.id)
        let entity = existing ?? DebtEntity(context: stack.context)
        
        entity.update(from: debt)
        
        if let payment {
            DebtPaymentEntity(context: stack.context).update(from: payment, debt: entity)
        }
        
        try stack.save()
        try reload()
        
        if existing == nil {
            lastAdded = debt
        }
    }
    
    func delete(_ debt: Debt) throws {
        guard let entity = try stack.first(DebtEntity.self, id: debt.id) else { return }
        
        stack.context.delete(entity)
        try stack.save()
        try reload()
    }
    
    func save(_ payment: DebtPayment) throws {
        guard let debt = try stack.first(DebtEntity.self, id: payment.debtID) else {
            throw CocoaError(.validationMissingMandatoryProperty)
        }
        
        let entity = try stack.first(DebtPaymentEntity.self, id: payment.id) ?? DebtPaymentEntity(context: stack.context)
        entity.update(from: payment, debt: debt)
        try stack.save()
        try reload()
    }
    
    func delete(_ payment: DebtPayment) throws {
        guard let entity = try stack.first(DebtPaymentEntity.self, id: payment.id) else { return }
        
        stack.context.delete(entity)
        try stack.save()
        try reload()
    }
    
    func refresh() {
        try? reload()
    }
    
    private func reload() throws {
        stored = try stack
            .fetch(DebtEntity.self, sortedBy: #keyPath(DebtEntity.createdAt))
            .compactMap(\.debt)
        
        let payments = try stack.fetch(DebtPaymentEntity.self, sortedBy: newestFirst).compactMap(\.payment)
        paymentsByDebt = Dictionary(grouping: payments, by: \.debtID)
        revision += 1
    }
}
