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
    
    var lockedDebts: [Debt] {
        Array(unpaid.dropFirst(activeDebts.count))
    }
    
    var canAdd: Bool {
        PremiumRules.canAddDebt(to: activeDebts.count, isPremium: purchases.isPremium)
    }
    
    private(set) var repaidDebts: [Debt] = []
    private(set) var lastAdded: Debt?
    private(set) var revision = 0
    
    private var stored: [Debt] = []
    private var unpaid: [Debt] = []
    private var paymentsByDebt: [UUID: [DebtPayment]] = [:]
    private var repaidSums: [UUID: Decimal] = [:]
    
    private var newestFirst: [NSSortDescriptor] {
        [
            NSSortDescriptor(key: #keyPath(DebtPaymentEntity.day), ascending: false),
            NSSortDescriptor(key: #keyPath(DebtPaymentEntity.createdAt), ascending: false)
        ]
    }
    
    private let stack: CoreDataStack
    private let purchases: PurchaseManager
    private let calculator = DebtCalculator()
    
    init(stack: CoreDataStack = .shared, purchases: PurchaseManager = .shared) {
        self.stack = stack
        self.purchases = purchases
        refresh()
        stack.observeChanges { [weak self] in self?.refresh() }
    }
    
    func hasDebts(_ kind: DebtKind) -> Bool {
        stored.contains { $0.kind == kind }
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
        repaidSums[debtID] ?? 0
    }
    
    func isRepaid(_ debtID: UUID) -> Bool {
        repaidDebts.contains { $0.id == debtID }
    }
    
    func reopens(_ debt: Debt, repaid: Decimal) -> Bool {
        isRepaid(debt.id) && !calculator.isRepaid(debt, repaid: repaid)
    }
    
    func allowsReopening(_ debt: Debt, repaid: Decimal) -> Bool {
        !reopens(debt, repaid: repaid) || canAdd
    }
    
    func keepingRepaidCurrency(_ proposal: Debt) -> Debt {
        guard let stored = debt(id: proposal.id), hasPayments(proposal.id) else { return proposal }
        
        var kept = proposal
        kept.currencyCode = stored.currencyCode
        return kept
    }
    
    func color(of debt: Debt) -> ShareColor {
        .goal(stored.firstIndex { $0.id == debt.id } ?? stored.count)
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
        guard try stack.delete(DebtEntity.self, id: debt.id) else { return }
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
        guard try stack.delete(DebtPaymentEntity.self, id: payment.id) else { return }
        try reload()
    }
    
    func refresh() {
        Log.store.attempt("Debts not loaded") { try reload() }
    }
    
    private func reload() throws {
        stored = try stack
            .fetch(DebtEntity.self, sortedBy: #keyPath(DebtEntity.createdAt))
            .compactMap(\.debt)
        
        let payments = try stack.fetch(DebtPaymentEntity.self, sortedBy: newestFirst).compactMap(\.payment)
        paymentsByDebt = Dictionary(grouping: payments, by: \.debtID)
        repaidSums = paymentsByDebt.mapValues { calculator.repaid(by: $0) }
        unpaid = stored.filter { !calculator.isRepaid($0, repaid: repaid(of: $0.id)) }
        repaidDebts = stored.filter { calculator.isRepaid($0, repaid: repaid(of: $0.id)) }
        revision += 1
    }
}

// MARK: - Shared
extension DebtStore {
    static var shared: DebtStore {
        AppDependencies.scoped?.debts ?? live
    }
    
    private static let live = DebtStore()
}
