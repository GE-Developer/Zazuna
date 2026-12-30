//
//  TotalsCalculatorTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

struct TotalsCalculatorTests {
    private let calculator = TotalsCalculator()
    private let today = Fixture.day("2026-03-10")
    private let afternoon = Fixture.day("2026-03-10").addingTimeInterval(15 * 3600)
    
    private func cost(_ payment: Payment, _ mode: CostMode, _ period: CostPeriod, today: Date? = nil) -> Decimal? {
        calculator.cost(of: payment, mode: mode, period: period, today: today ?? afternoon, convert: Fixture.sameCurrency)
    }
    
    private func billWithActualAmounts() -> Payment {
        var bill = Fixture.payment(name: "Электричество", kind: .expense, amount: nil, first: "2026-01-10")
        bill.setPaidAmount(3000, on: Fixture.day("2026-01-10"))
        bill.setPaidAmount(3100, on: Fixture.day("2026-02-10"))
        bill.setPaidAmount(3200, on: Fixture.day("2026-03-10"))
        return bill
    }
    
    @Test(arguments: [
        (BillingCycle.monthly, Decimal(300), CostPeriod.month, Decimal(300)),
        (.yearly, 1200, .month, 100),
        (.yearly, 1200, .year, 1200),
        (.monthly, 100, .year, 1200),
        (.weekly, 70, .week, 70),
        (.quarterly, 300, .month, 100),
        (.semiannual, 600, .month, 100)
    ])
    func timeAdjustedCost(cycle: BillingCycle, amount: Decimal, period: CostPeriod, expected: Decimal) {
        let payment = Fixture.payment(amount: amount, cycle: cycle, first: "2026-01-01")
        let cost = calculator.cost(of: payment, mode: .timeAdjusted, period: period, today: today, convert: Fixture.sameCurrency)
        
        #expect(cost == expected)
    }
    
    @Test func finishedPaymentCostsNothingInAverages() {
        let payment = Fixture.payment(first: "2026-01-15", last: "2026-02-15")
        let summary = calculator.summary(of: [payment], mode: .timeAdjusted, period: .month, today: today, convert: Fixture.sameCurrency)
        
        #expect(summary == CostSummary(amount: 0, excludedCount: 0))
    }
    
    @Test func billedSoFarAndStillToPaySplitTheMonth() {
        let payment = Fixture.payment(amount: 10, cycle: .weekly, first: "2026-03-02")
        let month = DateInterval(start: Fixture.day("2026-03-01"), end: Fixture.day("2026-04-01"))
        
        let billed = calculator.cost(of: payment, mode: .billedSoFar, period: .month, today: today, convert: Fixture.sameCurrency)
        let left = calculator.cost(of: payment, mode: .stillToPay, period: .month, today: today, convert: Fixture.sameCurrency)
        let whole = calculator.billed(of: [payment], in: month, convert: Fixture.sameCurrency).amount
        
        #expect(billed == 20)
        #expect(left == 30)
        #expect(whole == 50)
    }
    
    @Test func chargeDueTodayIsStillToPay() {
        let payment = Fixture.payment(amount: 10, cycle: .weekly, first: "2026-03-02")
        let dueDay = Fixture.day("2026-03-09")
        
        #expect(calculator.cost(of: payment, mode: .billedSoFar, period: .month, today: dueDay, convert: Fixture.sameCurrency) == 10)
        #expect(calculator.cost(of: payment, mode: .stillToPay, period: .month, today: dueDay, convert: Fixture.sameCurrency) == 40)
    }
    
    @Test func paymentWithoutAmountAddsNothing() {
        let payments = [Fixture.payment(amount: nil), Fixture.payment(amount: 50)]
        let summary = calculator.summary(of: payments, mode: .timeAdjusted, period: .month, today: today, convert: Fixture.sameCurrency)
        
        #expect(summary == CostSummary(amount: 50, excludedCount: 0))
    }
    
    @Test func currencyWithoutRateIsExcluded() {
        let payments = [Fixture.payment(amount: 10, code: "USD"), Fixture.payment(amount: 50)]
        let convert: TotalsCalculator.Conversion = { amount, code in code == "USD" ? nil : amount }
        let summary = calculator.summary(of: payments, mode: .timeAdjusted, period: .month, today: today, convert: convert)
        
        #expect(summary == CostSummary(amount: 50, excludedCount: 1))
    }
    
    @Test func amountsAreConvertedToTheBaseCurrency() {
        let payments = [Fixture.payment(amount: 10, code: "USD"), Fixture.payment(amount: 50)]
        let convert: TotalsCalculator.Conversion = { amount, code in code == "USD" ? amount * 90 : amount }
        let summary = calculator.summary(of: payments, mode: .timeAdjusted, period: .month, today: today, convert: convert)
        
        #expect(summary.amount == 950)
    }
    
    @Test func paidAmountReplacesThePlannedPrice() {
        var payment = Fixture.payment(amount: 100, first: "2026-01-15")
        payment.setPaidAmount(120, on: Fixture.day("2026-02-15"))
        let february = DateInterval(start: Fixture.day("2026-02-01"), end: Fixture.day("2026-03-01"))
        
        #expect(calculator.billed(of: [payment], in: february, convert: Fixture.sameCurrency).amount == 120)
    }
    
    @Test func pastPriceAppliesUntilItsEnd() {
        var payment = Fixture.payment(amount: 100, first: "2026-01-15")
        payment.pastPrices = [PastPrice(amount: 80, end: Fixture.day("2026-02-01"))]
        let quarter = DateInterval(start: Fixture.day("2026-01-01"), end: Fixture.day("2026-04-01"))
        
        #expect(calculator.billed(of: [payment], in: quarter, convert: Fixture.sameCurrency).amount == 280)
    }
    
    @Test func pausedChargesAreNotBilled() {
        var payment = Fixture.payment(amount: 100, first: "2026-01-15")
        payment.pauses = [PausePeriod(start: Fixture.day("2026-02-01"), end: Fixture.day("2026-03-01"))]
        let quarter = DateInterval(start: Fixture.day("2026-01-01"), end: Fixture.day("2026-04-01"))
        
        #expect(calculator.billed(of: [payment], in: quarter, convert: Fixture.sameCurrency).amount == 200)
    }
    
    @Test func pauseMadeOnTheDueDayStillBillsThatDay() {
        var payment = Fixture.payment(amount: 100, first: "2026-01-15")
        payment.setPaidAmount(120, on: Fixture.day("2026-02-15"))
        payment.togglePause(today: Fixture.day("2026-02-15").addingTimeInterval(15 * 3600), from: Fixture.day("2026-02-16"))
        let quarter = DateInterval(start: Fixture.day("2026-01-01"), end: Fixture.day("2026-04-01"))
        let february = DateInterval(start: Fixture.day("2026-02-01"), end: Fixture.day("2026-03-01"))
        
        #expect(calculator.billed(of: [payment], in: quarter, convert: Fixture.sameCurrency).amount == 220)
        #expect(calculator.billed(of: [payment], in: february, convert: Fixture.sameCurrency).amount == 120)
    }
    
    @Test func billMarkedPaidOnItsDueDayCountsAsPaidThisMonth() {
        let bill = billWithActualAmounts()
        let paid = calculator.summary(of: [bill], mode: .billedSoFar, period: .month, today: afternoon, convert: Fixture.sameCurrency)
        let left = calculator.summary(of: [bill], mode: .stillToPay, period: .month, today: afternoon, convert: Fixture.sameCurrency)
        let expectedPaid = Decimal(3200)
        
        #expect(paid.amount == expectedPaid)
        #expect(left == CostSummary())
    }
    
    @Test func billedSoFarPlusStillToPayIsTheWholePeriod() {
        let payments = [
            Fixture.payment(amount: 100, cycle: .weekly, first: "2026-01-05"),
            Fixture.payment(amount: 30, cycle: .daily, first: "2026-02-20"),
            Fixture.payment(amount: 1200, cycle: .yearly, first: "2025-03-10"),
            Fixture.payment(amount: 500, cycle: .quarterly, first: "2025-12-31")
        ]
        
        for period in [CostPeriod.week, .month, .year] {
            let interval = Fixture.calendar.dateInterval(of: period.component, for: afternoon)!
            let whole = calculator.billed(of: payments, in: interval, convert: Fixture.sameCurrency).amount
            let paid = calculator.summary(of: payments, mode: .billedSoFar, period: period, today: afternoon, convert: Fixture.sameCurrency).amount
            let left = calculator.summary(of: payments, mode: .stillToPay, period: period, today: afternoon, convert: Fixture.sameCurrency).amount
            
            #expect(paid + left == whole)
        }
    }
    
    @Test func yearlyChargeOnDecember31IsLeftForTheYearUntilThatDay() {
        let payment = Fixture.payment(amount: 1200, cycle: .yearly, first: "2025-12-31")
        let lastDay = Fixture.day("2026-12-31").addingTimeInterval(20 * 3600)
        let expected = Decimal(1200)
        
        #expect(cost(payment, .stillToPay, .year, today: lastDay) == expected)
        #expect(cost(payment, .billedSoFar, .year, today: lastDay) == 0)
        #expect(cost(payment, .stillToPay, .year, today: Fixture.day("2027-01-01")) == expected)
    }
    
    @Test func dailyAndWeeklyAveragesUseOccurrencesPerYear() {
        let daily = Fixture.payment(amount: 12, cycle: .daily, first: "2026-01-01")
        let biweekly = Fixture.payment(amount: 26, cycle: .biweekly, first: "2026-01-01")
        let dailyPerMonth = Decimal(365)
        let biweeklyPerYear = Decimal(676)
        
        #expect(cost(daily, .timeAdjusted, .month) == dailyPerMonth)
        #expect(cost(biweekly, .timeAdjusted, .year) == biweeklyPerYear)
        #expect(cost(daily, .timeAdjusted, .day) == 12)
    }
    
    @Test func averageOfAFuturePaymentIsCountedAndOfAFinishedOneIsNot() {
        let future = Fixture.payment(amount: 300, first: "2026-06-01")
        let finished = Fixture.payment(amount: 300, first: "2025-01-01", last: "2026-03-01")
        let expected = Decimal(300)
        
        #expect(cost(future, .timeAdjusted, .month) == expected)
        #expect(cost(finished, .timeAdjusted, .month) == 0)
    }
    
    @Test func onlyPricedPaymentsWithoutARateAreExcluded() {
        let payments = [
            Fixture.payment(amount: nil, first: "2026-03-20"),
            Fixture.payment(amount: 10, code: "GEL", first: "2026-03-20"),
            Fixture.payment(amount: nil, code: "GEL", first: "2026-03-20"),
            Fixture.payment(amount: 40, first: "2026-03-20")
        ]
        let convert: TotalsCalculator.Conversion = { amount, code in code == "GEL" ? nil : amount }
        let summary = calculator.summary(of: payments, mode: .stillToPay, period: .month, today: afternoon, convert: convert)
        
        #expect(summary == CostSummary(amount: 40, excludedCount: 1))
    }
    
    @Test func priceChangeSplitsTheMonthAndPausedPaymentCostsNothing() {
        var payment = Fixture.payment(amount: 200, cycle: .weekly, first: "2026-03-02")
        payment.pastPrices = [PastPrice(amount: 100, end: Fixture.day("2026-03-10"))]
        var paused = Fixture.payment(amount: 999, cycle: .weekly, first: "2026-03-02")
        paused.togglePause(today: Fixture.day("2026-03-05"))
        let paid = Decimal(200)
        let left = Decimal(600)
        
        #expect(cost(payment, .billedSoFar, .month) == paid)
        #expect(cost(payment, .stillToPay, .month) == left)
        #expect(cost(paused, .billedSoFar, .month) == 999)
        #expect(cost(paused, .stillToPay, .month) == 0)
    }
}
