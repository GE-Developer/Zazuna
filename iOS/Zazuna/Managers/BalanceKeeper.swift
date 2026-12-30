//
//  BalanceKeeper.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
struct BalanceKeeper {
    private let store: BalanceStore
    private let service: BalanceService
    private let payments: PaymentStore
    private let spends: SpendStore
    private let incomes: SpendStore
    private let chunkSize = 100
    
    init(
        store: BalanceStore = .shared,
        service: BalanceService = .shared,
        payments: PaymentStore = .shared,
        spends: SpendStore = .shared,
        incomes: SpendStore = .incomes
    ) {
        self.store = store
        self.service = service
        self.payments = payments
        self.spends = spends
        self.incomes = incomes
    }
    
    func delete(_ payment: Payment, now: Date) throws {
        let shifts = service.shifts(deleting: payment, now: now)
        defer { store.refresh() }
        
        try payments.delete(payment) {
            if let shifts {
                try store.stage(shifts, replacing: payment.id)
            }
        }
    }
    
    func delete(_ spend: Spend, now: Date) throws {
        let shifts = service.shifts(deleting: spend, now: now)
        defer { store.refresh() }
        
        try journal(for: spend.kind).delete(spend) {
            if let shifts {
                try store.stage(shifts, replacing: spend.id)
            }
        }
    }
    
    func delete(spendIDs: [UUID], incomeIDs: [UUID], paymentIDs: [UUID], now: Date, deleted: ([UUID]) -> Void) async throws {
        defer {
            store.refresh()
            spends.refresh()
            incomes.refresh()
        }
        
        if !paymentIDs.isEmpty {
            let removed = payments.payments(ids: paymentIDs)
            let kept = service.shifts(deleting: BalanceItems(payments: removed), now: now)
            try payments.delete(removed) { try store.stage(kept) }
            deleted(paymentIDs)
        }
        
        let records = spendIDs.map { (id: $0, kind: JournalKind.spending) } + incomeIDs.map { (id: $0, kind: JournalKind.income) }
        
        try await spends.stack.saveInChunks(records, size: chunkSize) { chunk in
            let items = BalanceItems(
                spends: spends.spends(ids: chunk.filter { $0.kind == .spending }.map { $0.id }),
                incomes: incomes.spends(ids: chunk.filter { $0.kind == .income }.map { $0.id })
            )
            let kept = service.shifts(deleting: items, now: now)
            
            try spends.stack.save {
                try spends.stageDeletion(ids: items.spends.map { $0.id })
                try incomes.stageDeletion(ids: items.incomes.map { $0.id })
                try store.stage(kept)
            }
            
            deleted(chunk.map { $0.id })
        }
    }
    
    private func journal(for kind: JournalKind) -> SpendStore {
        kind == .income ? incomes : spends
    }
}
