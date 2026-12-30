//
//  ImportSaver.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
struct ImportSaver {
    private let payments: PaymentStore
    private let history: ImportHistoryStore
    private let spends = SpendStore.shared
    private let incomes = SpendStore.incomes
    private let totals = MonthTotals()
    private let catalog = ServiceCatalog.shared
    
    init(payments: PaymentStore = .shared, history: ImportHistoryStore = .shared) {
        self.payments = payments
        self.history = history
    }
    
    func save(_ drafts: [ImportDraft], files: [String]) async throws -> ImportRecord {
        let generation = history.generation
        let now = AppDependencies.now
        let day = Calendar.zazuna.dayString(from: now)
        let journal = drafts.compactMap(\.spend).map { stamped($0, day: day) }
        let plans = drafts.compactMap(\.payment).map { stamped($0, day: day) }
        var record = ImportRecord(spendIDs: [], incomeIDs: [], paymentIDs: [], id: UUID(), date: now, files: files)
        
        do {
            try await spends.insert(journal.filter { $0.kind == .spending }) { record.spendIDs += $0 }
            try await incomes.insert(journal.filter { $0.kind == .income }) { record.incomeIDs += $0 }
            record.paymentIDs = try payments.insert(plans)
        } catch let error as CancellationError {
            throw error
        } catch {
            Log.imports.failure("Records not saved", error)
            await remember(record, from: generation)
            throw error
        }
        
        await remember(record, from: generation)
        return record
    }
    
    private func remember(_ record: ImportRecord, from generation: Int) async {
        guard record.count > 0 else { return }
        await history.add(record, from: generation)
    }
    
    private func stamped(_ spend: Spend, day: String) -> Spend {
        var spend = totals.snapshot(of: spend)
        spend.importDay = day
        return spend
    }
    
    private func stamped(_ payment: Payment, day: String) -> Payment {
        var payment = payment
        if let service = catalog.service(named: payment.name, for: payment.kind) {
            payment.apply(service)
        }
        payment.importDay = day
        return payment
    }
}
