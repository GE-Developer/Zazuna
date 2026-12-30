//
//  IncomeJournalTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
struct IncomeJournalTests {
    private let stack = memoryStack()
    
    @Test func journalMonthsLeaveOutRecordsOfRecurringIncome() throws {
        let incomes = SpendStore(stack: stack, kind: .income)
        let plans = IncomePlanStore(stack: stack, incomes: incomes)
        let plan = Fixture.plan(first: "2026-11-05")
        try plans.save(plan)
        try incomes.save(Fixture.record(.income, 5_000, on: "2026-10-12", note: "Кэшбэк"))
        try incomes.save(Fixture.record(.income, 90_000, on: "2026-11-05", plan: plan, planDay: "2026-11-05"))
        
        #expect(incomes.months == Fixture.days("2026-11-01", "2026-10-01"))
        #expect(incomes.journalMonths == Fixture.days("2026-10-01"))
        #expect(incomes.months(including: Fixture.days("2026-12-01")) == Fixture.days("2026-12-01", "2026-11-01", "2026-10-01"))
    }
    
    @Test func spendingJournalMonthsAreAllItsMonths() throws {
        let spends = SpendStore(stack: stack, kind: .spending)
        try spends.save(Fixture.record(.spending, on: "2026-09-03"))
        try spends.save(Fixture.record(.spending, on: "2026-11-03"))
        
        #expect(spends.journalMonths == spends.months)
    }
    
    @Test func oneTimeJournalLeavesOutRecurringIncomeButTheBalanceCountsBoth() throws {
        let spending = SpendStore(stack: stack)
        let incomes = SpendStore(stack: stack, kind: .income)
        let plans = IncomePlanStore(stack: stack, incomes: incomes)
        let currency = CurrencyManager(
            defaults: TestPlace.defaults(),
            cacheURL: TestPlace.root.appending(path: UUID().uuidString)
        )
        currency.baseCode = "RUB"
        let salary = Fixture.plan(first: "2026-09-05")
        try plans.save(salary)
        try incomes.save(Fixture.record(.income, 90_000, on: "2026-11-05", plan: salary, planDay: "2026-11-05", planAmount: 90_000))
        try incomes.save(Fixture.record(.income, 90_000, on: "2026-10-05", plan: salary, planDay: "2026-10-05", planAmount: 90_000))
        try incomes.save(Fixture.record(.income, 5_000, on: "2026-11-12", note: "Кэшбэк"))
        try spending.save(Fixture.record(.spending, 700, on: "2026-11-13"))
        
        let today = Fixture.day("2026-11-28")
        let totals = MonthTotals(paymentStore: PaymentStore(stack: stack, purchases: Fixture.purchases()), spendStore: spending, currency: currency)
        let journal = incomes.spends(inMonthOf: today).filter { $0.planID == nil }
        let cashback: Decimal = 5_000
        let income: Decimal = 95_000
        let remainder: Decimal = 94_300
        
        #expect(incomes.journalMonths == Fixture.days("2026-11-01"))
        #expect(incomes.months(including: Fixture.days("2026-11-01")) == Fixture.days("2026-11-01", "2026-10-01"))
        #expect(totals.summary(of: journal) == CostSummary(amount: cashback))
        #expect(totals.summary(of: incomes.spends(inMonthOf: today)).amount == income)
        #expect(income - totals.outgoing(inMonthOf: today, today: today).amount == remainder)
    }
    
    @Test func searchSkipsReceiptsOfRecurringIncomeBeforeItsLimit() async throws {
        let incomes = SpendStore(stack: stack, kind: .income)
        let plans = IncomePlanStore(stack: stack, incomes: incomes)
        let salary = Fixture.plan(first: "2026-01-05")
        try plans.save(salary)
        
        for _ in 0..<201 {
            try incomes.save(Fixture.record(.income, 90_000, on: "2026-11-05", note: "Зарплата", plan: salary, planDay: "2026-11-05"))
        }
        
        try incomes.save(Fixture.record(.income, 3_000, on: "2026-10-01", note: "Зарплата у друга"))
        
        #expect(try await incomes.loadSearch("зарп", categoryIDs: []).map(\.note) == ["Зарплата у друга"])
    }
}
