//
//  MonthTotals.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
struct MonthTotals {
    var lockedNote: String? {
        paymentStore.lockedPayments.isEmpty ? nil : L10n("Trends.locked")
    }
    
    private let paymentStore: PaymentStore
    private let spendStore: SpendStore
    private let currency: CurrencyManager
    private let calculator = SpendCalculator()
    private let months = MonthBalanceCalculator()
    
    init(
        paymentStore: PaymentStore = .shared,
        spendStore: SpendStore = .shared,
        currency: CurrencyManager = .shared
    ) {
        self.paymentStore = paymentStore
        self.spendStore = spendStore
        self.currency = currency
    }
    
    func regular(inMonthOf date: Date, today: Date) -> CostSummary {
        months.billed(of: paymentStore.payments, inMonthOf: date, today: today, convert: currency.convertToBase)
    }
    
    func outgoing(inMonthOf date: Date, today: Date) -> CostSummary {
        months.outgoing(
            payments: paymentStore.payments,
            spends: spendStore.spends(inMonthOf: date),
            inMonthOf: date,
            today: today,
            baseCode: currency.baseCode,
            convert: currency.convertToBase
        )
    }
    
    func summary(of spends: [Spend]) -> CostSummary {
        calculator.summary(of: spends, baseCode: currency.baseCode, convert: currency.convertToBase)
    }
    
    func baseAmount(of spend: Spend) -> Decimal? {
        calculator.baseAmount(of: spend, baseCode: currency.baseCode, convert: currency.convertToBase)
    }
    
    func snapshot(of spend: Spend) -> Spend {
        calculator.snapshot(of: spend, baseCode: currency.baseCode, convert: currency.convertToBase)
    }
}
