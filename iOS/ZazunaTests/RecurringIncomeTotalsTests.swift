//
//  RecurringIncomeTotalsTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

struct RecurringIncomeTotalsTests {
    private let totals = TotalsCalculator(calendar: Fixture.calendar)
    private let today = Fixture.day("2026-11-28")
    private let rublesOnly: TotalsCalculator.Conversion = { amount, code in code == "RUB" ? amount : nil }
    
    @Test func perMonthAddsEveryPlanByItsCycle() {
        let salary = Fixture.plan(amount: 90_000, cycle: .monthly)
        let side = Fixture.plan("Подработка", amount: 5_000, cycle: .weekly)
        let summary = totals.summary(of: [salary, side], period: .month, today: today, convert: rublesOnly)
        
        #expect(summary.amount == 90_000 + 5_000 * BillingCycle.weekly.occurrencesPerYear / 12)
        #expect(summary.excludedCount == 0)
    }
    
    @Test func perYearAndPerDayUseTheSameYearlyAmount() {
        let salary = Fixture.plan(amount: 90_000, cycle: .monthly)
        
        #expect(totals.summary(of: [salary], period: .year, today: today, convert: rublesOnly).amount == 1_080_000)
        #expect(totals.summary(of: [salary], period: .day, today: today, convert: rublesOnly).amount == Decimal(1_080_000) / 365)
    }
    
    @Test func unknownAmountsAddNothingAndMissingRatesAreCounted() {
        let varies = Fixture.plan("Чаевые", amount: nil)
        let dollars = Fixture.plan("Фриланс", amount: 100, code: "USD")
        let summary = totals.summary(of: [varies, dollars], period: .month, today: today, convert: rublesOnly)
        
        #expect(summary.amount == 0)
        #expect(summary.excludedCount == 1)
    }
    
    @Test func pausedPlanAddsNothing() {
        var paused = Fixture.plan(amount: 90_000)
        paused.togglePause(today: Fixture.day("2026-10-01"))
        
        #expect(totals.summary(of: [paused], period: .month, today: today, convert: rublesOnly).amount == 0)
    }
    
    @Test(arguments: BillingCycle.allCases, CostPeriod.allCases)
    func everyCycleIsBroughtToEveryPeriod(cycle: BillingCycle, period: CostPeriod) {
        let plan = Fixture.plan(amount: 1_200, cycle: cycle, first: "2026-01-01")
        let expected = Decimal(1_200) * cycle.occurrencesPerYear / period.countPerYear
        
        #expect(totals.summary(of: [plan], period: period, today: today, convert: rublesOnly).amount == expected)
    }
    
    @Test func pausedAndActiveTogetherCountOnlyTheActiveOne() {
        var paused = Fixture.plan("Аренда", amount: 30_000)
        paused.togglePause(today: Fixture.day("2026-11-10"))
        let active = Fixture.plan(amount: 90_000)
        let both = totals.summary(of: [paused, active], period: .month, today: today, convert: rublesOnly)
        let salary: Decimal = 90_000
        
        #expect(both == CostSummary(amount: salary))
    }
}
