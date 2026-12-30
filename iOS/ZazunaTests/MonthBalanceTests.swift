//
//  MonthBalanceTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

struct MonthBalanceTests {
    private let calculator = MonthBalanceCalculator(calendar: Fixture.calendar)
    private let today = Fixture.day("2026-11-27")
    
    private let monthly = Fixture.payment(name: "Связь", amount: 1_000, first: "2026-01-10")
    private let tomorrow = Fixture.payment(name: "Кино", amount: 500, first: "2026-01-28")
    
    @Test func outgoingIsPaymentsChargedByTodayPlusExpenses() {
        let dueToday = Fixture.payment(amount: 50, first: "2026-01-27")
        let spends = [Fixture.record(.spending, 300, on: "2026-11-03"), Fixture.record(.spending, 200, on: "2026-11-27")]
        let outgoing = calculator.outgoing(
            payments: [monthly, tomorrow, dueToday],
            spends: spends,
            inMonthOf: today,
            today: today,
            baseCode: "RUB",
            convert: Fixture.sameCurrency
        )
        
        #expect(outgoing == CostSummary(amount: 1_550))
    }
    
    @Test func pastMonthCountsEveryPaymentOfThatMonth() {
        let outgoing = calculator.outgoing(
            payments: [monthly, tomorrow],
            spends: [Fixture.record(.spending, 700, on: "2026-10-12")],
            inMonthOf: Fixture.day("2026-10-01"),
            today: today,
            baseCode: "RUB",
            convert: Fixture.sameCurrency
        )
        
        #expect(outgoing.amount == 2_200)
    }
}

struct IncomeShareTests {
    private let calculator = SpendCalculator()
    private let salary = PaymentCategory(preset: .salary, kind: .income, sortOrder: 0)
    private let sideJob = PaymentCategory(preset: .sideJob, kind: .income, sortOrder: 1)
    private let groceries = PaymentCategory(preset: .groceries, kind: .spending, sortOrder: 0)
    
    @Test func incomeIsGroupedByIncomeCategoriesInTheMainCurrency() {
        var snapshot = Fixture.record(.income, 10, code: "EUR", categoryID: sideJob.id)
        snapshot.baseCode = "RUB"
        snapshot.baseAmount = 1_000
        let records = [
            Fixture.record(.income, 90_000, categoryID: salary.id),
            Fixture.record(.income, 100, code: "USD", categoryID: salary.id),
            Fixture.record(.income, 12_400, categoryID: sideJob.id),
            snapshot,
            Fixture.record(.income, 5_000, categoryID: groceries.id),
            Fixture.record(.income, 700)
        ]
        let groups = calculator.groups(of: records, categories: [salary, sideJob, groceries], baseCode: "RUB") { Fixture.exchange($0, $1, "RUB") }
        let amounts = Dictionary(uniqueKeysWithValues: groups.map { ($0.category?.id, $0.summary.amount) })
        
        #expect(amounts == [salary.id: 99_000, sideJob.id: 13_400, nil: 5_700])
    }
    
    @Test func balanceBarKeepsItsOrderAndPercentsAddUp() {
        let shares = ShareCalculator().shares(inOrder: [
            (id: "payments", title: "Платежи", color: .tone(.caramel), amount: 48_650),
            (id: "spending", title: "Расходы", color: .tone(.hamster), amount: 38_420),
            (id: "left", title: "Остаток", color: .income, amount: 82_190)
        ])
        
        #expect(shares.map(\.id) == ["payments", "spending", "left"])
        #expect(shares.map(\.percent) == [29, 23, 48])
        #expect(shares.map(\.percent).reduce(0, +) == 100)
    }
}
