//
//  BalanceService.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class BalanceService {
    @ObservationIgnored private var loadedKey: [AnyHashable]?
    @ObservationIgnored private var generation = 0
    
    var key: [AnyHashable] {
        [
            store.revision, paymentStore.revision, paymentStore.payments.count,
            spendStore.revision, incomeStore.revision, currency.baseCode, currency.rates?.updatedAt
        ]
    }
    
    private(set) var current: BalanceState?
    
    private var calculator: BalanceCalculator {
        BalanceCalculator(calendar: .zazuna)
    }
    
    private var activeShifts: [BalanceRecord] {
        let present = presentItems(among: Set(store.shifts.map { $0.item }))
        return store.shifts.filter { !present.contains($0.item) }.map { $0.record }
    }
    
    private let store: BalanceStore
    private let paymentStore: PaymentStore
    private let spendStore: SpendStore
    private let incomeStore: SpendStore
    private let currency: CurrencyManager
    
    init(
        store: BalanceStore = .shared,
        payments: PaymentStore = .shared,
        spends: SpendStore = .shared,
        incomes: SpendStore = .incomes,
        currency: CurrencyManager = .shared
    ) {
        self.store = store
        paymentStore = payments
        spendStore = spends
        incomeStore = incomes
        self.currency = currency
    }
    
    func load(today: Date, excluding recordID: UUID? = nil) async throws -> BalanceState {
        let baseCode = currency.baseCode
        let records = store.records.filter { $0.id != recordID }
        guard let latest = records.last else { return BalanceState(baseCode: baseCode, summary: nil, widget: nil, movement: nil) }
        
        let shifts = activeShifts
        let payments = paymentStore.payments
        let convert = currency.conversion
        let calculator = self.calculator
        let journals = try await self.journals(since: Calendar.zazuna.dayString(from: latest.day))
        
        return await OffMain.run {
            let summary = calculator.summary(
                records: records,
                shifts: shifts,
                payments: payments,
                spends: journals.spends,
                incomes: journals.incomes,
                today: today,
                baseCode: baseCode,
                convert: convert
            )
            guard let summary, let amount = summary.amount else { return BalanceState(baseCode: baseCode, summary: summary, widget: nil, movement: nil) }
            
            let changes = calculator.changes(
                records: records,
                spends: journals.spends,
                incomes: journals.incomes,
                today: today,
                baseCode: baseCode,
                convert: convert
            )
            let movement = calculator.movement(
                records: records,
                payments: payments,
                spends: journals.spends,
                incomes: journals.incomes,
                today: today,
                baseCode: baseCode,
                convert: convert
            )
            let widget = WidgetBalance(day: Calendar.zazuna.dayString(from: today), amount: amount, excludedCount: summary.excludedCount, changes: changes)
            return BalanceState(baseCode: baseCode, summary: summary, widget: widget, movement: movement)
        }
    }
    
    func steps() async throws -> [BalanceStep] {
        guard let start = store.start else { return [] }
        
        let records = store.records
        let shifts = activeShifts
        let payments = paymentStore.payments
        let baseCode = currency.baseCode
        let convert = currency.conversion
        let calculator = self.calculator
        let journals = try await self.journals(since: Calendar.zazuna.dayString(from: start.day))
        
        return await OffMain.run {
            calculator.steps(
                records: records,
                shifts: shifts,
                payments: payments,
                spends: journals.spends,
                incomes: journals.incomes,
                baseCode: baseCode,
                convert: convert
            )
        }
    }
    
    func refresh(today: Date) async {
        let day = Calendar.zazuna.dayString(from: today)
        guard key + [day] != loadedKey else { return }
        
        let generation = self.generation
        guard let loaded = await KeyedLoad.value(key: { key + [day] }, load: { try await load(today: today) }), generation == self.generation else { return }
        
        current = loaded.value
        loadedKey = loaded.key
    }
    
    func reset() {
        current = nil
        loadedKey = nil
        generation += 1
    }
    
    func newDraft() -> BalanceDraft {
        guard store.hasRecords else {
            return BalanceDraft(id: UUID(), record: nil, isStart: true, amount: nil, currencyCode: currency.baseCode, computed: nil, isApproximate: false)
        }
        
        let code = current?.baseCode ?? currency.baseCode
        let summary = current?.summary
        let rounded = summary?.amount?.rounded(fractionDigits: CurrencyDigits.fractionDigits(of: code))
        return BalanceDraft(id: UUID(), record: nil, isStart: false, amount: rounded, currencyCode: code, computed: rounded, isApproximate: summary?.isApproximate ?? false)
    }
    
    func editDraft(for record: BalanceRecord) -> BalanceDraft {
        BalanceDraft(
            id: record.id,
            record: record,
            isStart: store.isStart(record),
            amount: record.amount,
            currencyCode: record.currencyCode,
            computed: nil,
            isApproximate: false
        )
    }
    
    func shifts(deleting payment: Payment, now: Date) -> [BalanceShift]? {
        guard let open = paymentStore.payment(id: payment.id) else { return nil }
        return shifts(of: open.id, removed: BalanceItems(payments: [open]), added: BalanceItems(payments: paymentStore.opened(byDeleting: [open])), now: now)
    }
    
    func shifts(deleting spend: Spend, now: Date) -> [BalanceShift]? {
        guard let stored = journal(for: spend.kind).spend(id: spend.id) else { return nil }
        return shifts(of: stored.id, removed: removal(of: stored), added: BalanceItems(), now: now)
    }
    
    func shifts(deleting items: BalanceItems, now: Date) -> [UUID: [BalanceShift]] {
        let open = items.payments.compactMap { paymentStore.payment(id: $0.id) }
        let opened = paymentStore.opened(byDeleting: items.payments)
        var result: [UUID: [BalanceShift]] = [:]
        
        for (index, payment) in open.enumerated() {
            result[payment.id] = shifts(of: payment.id, removed: BalanceItems(payments: [payment]), added: BalanceItems(payments: index == 0 ? opened : []), now: now)
        }
        
        for record in items.spends + items.incomes where record.importDay == nil {
            result[record.id] = shifts(of: record.id, removed: removal(of: record), added: BalanceItems(), now: now)
        }
        
        return result
    }
    
    private func journals(since day: String) async throws -> (spends: [Spend], incomes: [Spend]) {
        async let spends = spendStore.load(since: day)
        async let incomes = incomeStore.load(since: day)
        return try await (spends, incomes)
    }
    
    private func shifts(of item: UUID, removed: BalanceItems, added: BalanceItems, now: Date) -> [BalanceShift] {
        calculator.shifts(of: item, records: store.records, removed: removed, added: added, now: now, baseCode: currency.baseCode, convert: currency.conversion)
    }
    
    private func removal(of record: Spend) -> BalanceItems {
        record.kind == .income ? BalanceItems(incomes: [record]) : BalanceItems(spends: [record])
    }
    
    private func journal(for kind: JournalKind) -> SpendStore {
        kind == .income ? incomeStore : spendStore
    }
    
    private func presentItems(among items: Set<UUID>) -> Set<UUID> {
        guard !items.isEmpty else { return [] }
        
        let found = items.intersection((paymentStore.payments + paymentStore.lockedPayments).map { $0.id })
        let rest = Array(items.subtracting(found))
        let records = spendStore.spends(ids: rest) + incomeStore.spends(ids: rest)
        return found.union(records.map { $0.id })
    }
}

// MARK: - Shared
extension BalanceService {
    static var shared: BalanceService {
        AppDependencies.scoped?.balanceService ?? live
    }
    
    private static let live = BalanceService()
}
