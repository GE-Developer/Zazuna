//
//  TrendsHistory.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class TrendsHistory {
    @ObservationIgnored private var loadedKey: [AnyHashable]?
    
    var key: [AnyHashable] {
        [
            paymentStore.revision, purchases.isPremium, spendStore.revision, incomeStore.revision,
            categoryStore.revision, goalMoves.revision, currency.baseCode, currency.rates?.updatedAt
        ]
    }
    
    var hasRecords: Bool {
        !paymentStore.payments.isEmpty || spendStore.count() > 0 || incomeStore.count() > 0
    }
    
    var hasIncomeParts: Bool {
        goalMoves.allMoves.contains { $0.kind == .deposit && $0.incomeID != nil }
    }
    
    private(set) var months: [FlowMonth]?
    private(set) var baseCode: String?
    private(set) var version = 0
    
    private let paymentStore = PaymentStore.shared
    private let spendStore = SpendStore.shared
    private let incomeStore = SpendStore.incomes
    private let categoryStore = CategoryStore.shared
    private let goalMoves = GoalMoveStore.shared
    private let currency = CurrencyManager.shared
    private let purchases = PurchaseManager.shared
    
    func load(today: Date) async {
        let day = Calendar.zazuna.dayString(from: today)
        guard key + [day] != loadedKey else { return }
        guard let loaded = await KeyedLoad.value(key: { key + [day] }, load: { try await months(today: today) }) else { return }
        
        months = loaded.value.months
        baseCode = loaded.value.baseCode
        version += 1
        loadedKey = loaded.key
    }
    
    private func months(today: Date) async throws -> (months: [FlowMonth], baseCode: String) {
        let payments = paymentStore.payments
        let categories = categoryStore.categories
        let moves = goalMoves.allMoves
        let baseCode = currency.baseCode
        let convert = currency.conversion
        
        async let spends = spendStore.load()
        async let incomes = incomeStore.load()
        let journals = try await (spends: spends, incomes: incomes)
        
        let months = await OffMain.run {
            CashflowCalculator(calendar: .zazuna).months(
                payments: payments,
                spends: journals.spends,
                incomes: journals.incomes,
                moves: moves,
                categories: categories,
                today: today,
                baseCode: baseCode,
                convert: convert
            )
        }
        
        return (months, baseCode)
    }
}
