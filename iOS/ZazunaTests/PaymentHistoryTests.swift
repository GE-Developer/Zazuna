//
//  PaymentHistoryTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

struct PaymentHistoryTests {
    private let calculator = PaymentHistoryCalculator()
    private let afternoon = Fixture.day("2026-03-10").addingTimeInterval(15 * 3600)
    
    @Test func billMarkedPaidTodayIsAPastPaymentNotAnUpcomingOne() {
        var bill = Fixture.payment(name: "Электричество", kind: .expense, amount: nil, first: "2026-01-10")
        bill.setPaidAmount(3000, on: Fixture.day("2026-01-10"))
        bill.setPaidAmount(3100, on: Fixture.day("2026-02-10"))
        bill.setPaidAmount(3200, on: Fixture.day("2026-03-10"))
        let history = calculator.history(of: bill, today: afternoon)
        let total = Decimal(9300)
        
        #expect(history.entries.first?.date == Fixture.day("2026-04-10"))
        #expect(history.entries.first(where: { $0.date == Fixture.day("2026-03-10") })?.isUpcoming == false)
        #expect(history.totalSpent == total)
    }
    
    @Test func historyNumbersOnlyRealPaymentsAndSkipsPausedOnes() {
        var payment = Fixture.payment(amount: 100, first: "2026-01-10")
        payment.pauses = [PausePeriod(start: Fixture.day("2026-02-01"), end: Fixture.day("2026-03-01"))]
        let history = calculator.history(of: payment, today: afternoon)
        let total = Decimal(100)
        
        #expect(history.entries.map(\.date) == Fixture.days("2026-03-10", "2026-01-10"))
        #expect(history.entries.map(\.number) == [2, 1])
        #expect(history.entries.map(\.isUpcoming) == [true, false])
        #expect(history.totalSpent == total)
    }
    
    @Test func pausedAndFinishedPaymentsHaveNoUpcomingEntry() {
        var paused = Fixture.payment(amount: 100, first: "2026-01-10")
        paused.togglePause(today: Fixture.day("2026-02-20"))
        let finished = Fixture.payment(amount: 100, first: "2026-01-10", last: "2026-02-10")
        let total = Decimal(200)
        
        #expect(calculator.history(of: paused, today: afternoon).entries.allSatisfy { !$0.isUpcoming })
        #expect(calculator.history(of: paused, today: afternoon).totalSpent == total)
        #expect(calculator.history(of: finished, today: afternoon).entries.map(\.isUpcoming) == [false, false])
    }
    
    @Test func paymentPausedOnItsDueDayListsThatDayAtOnce() {
        var payment = Fixture.payment(amount: 100, first: "2026-01-10")
        payment.togglePause(today: afternoon, from: Fixture.day("2026-03-11"))
        let history = calculator.history(of: payment, today: afternoon)
        let total = Decimal(300)
        
        #expect(history.entries.map(\.date) == Fixture.days("2026-03-10", "2026-02-10", "2026-01-10"))
        #expect(history.entries.allSatisfy { !$0.isUpcoming })
        #expect(history.totalSpent == total)
    }
    
    @Test func futurePaymentShowsOnlyItsFirstChargeAndNothingSpent() {
        let payment = Fixture.payment(amount: 100, first: "2026-05-01")
        let history = calculator.history(of: payment, today: afternoon)
        
        #expect(history.entries.map(\.date) == Fixture.days("2026-05-01"))
        #expect(history.totalSpent == 0)
        #expect(calculator.history(of: Fixture.payment(amount: nil, first: "2026-05-01"), today: afternoon).totalSpent == nil)
    }
    
    @Test func historyUsesPaidThenPastPrices() {
        var payment = Fixture.payment(amount: 120, first: "2026-01-10")
        payment.pastPrices = [PastPrice(amount: 100, end: Fixture.day("2026-02-05"))]
        payment.setPaidAmount(90, on: Fixture.day("2026-02-10"))
        let history = calculator.history(of: payment, today: afternoon)
        let total = Decimal(190)
        let next = Decimal(120)
        
        #expect(history.entries.map(\.amount) == [next, 90, 100])
        #expect(history.totalSpent == total)
    }
}

struct PaymentPriceTests {
    @Test func rememberingPriceTwiceOnTheSameDayKeepsOneEntry() {
        var payment = Fixture.payment(amount: 100)
        payment.rememberPrice(90, until: Fixture.day("2026-03-01"))
        payment.rememberPrice(95, until: Fixture.day("2026-03-01"))
        
        #expect(payment.pastPrices == [PastPrice(amount: 90, end: Fixture.day("2026-03-01"))])
    }
    
    @Test func priceUsesPaidThenPastThenCurrentAmount() {
        var payment = Fixture.payment(amount: 100)
        payment.pastPrices = [PastPrice(amount: 80, end: Fixture.day("2026-02-01"))]
        payment.setPaidAmount(70, on: Fixture.day("2026-01-15"))
        
        #expect(payment.price(on: Fixture.day("2026-01-15")) == 70)
        #expect(payment.price(on: Fixture.day("2026-01-20")) == 80)
        #expect(payment.price(on: Fixture.day("2026-02-15")) == 100)
    }
}
