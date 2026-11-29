//
//  DateAndCodingTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

struct CalendarTests {
    @Test func dayStringRoundTrips() {
        let date = Fixture.day("2026-03-05")
        
        #expect(Fixture.calendar.dayString(from: date) == "2026-03-05")
        #expect(Fixture.calendar.date(fromDay: "2026-03-05") == date)
    }
    
    @Test(arguments: ["", "2026-03", "2026/03/05", "abc"])
    func invalidDayGivesNoDate(text: String) {
        #expect(Fixture.calendar.date(fromDay: text) == nil)
    }
}

struct DuePeriodTests {
    private let today = Fixture.day("2026-03-10")
    
    @Test(arguments: [
        ("2026-03-08", DuePeriod.today),
        ("2026-03-10", .today),
        ("2026-03-11", .tomorrow),
        ("2026-03-13", .days(3)),
        ("2026-03-17", .weeks(1)),
        ("2026-03-24", .weeks(2)),
        ("2026-04-10", .nextMonth),
        ("2026-04-12", .days(33)),
        ("2026-05-10", .months(2))
    ])
    func period(due: String, expected: DuePeriod) {
        #expect(DuePeriod(from: today, to: Fixture.day(due), calendar: Fixture.calendar) == expected)
    }
}

struct PausePeriodTests {
    @Test func startIsIncludedAndEndIsNot() {
        let pause = PausePeriod(start: Fixture.day("2026-03-01"), end: Fixture.day("2026-03-10"))
        
        #expect(pause.contains(Fixture.day("2026-03-01")))
        #expect(pause.contains(Fixture.day("2026-03-09")))
        #expect(!pause.contains(Fixture.day("2026-03-10")))
        #expect(!pause.contains(Fixture.day("2026-02-28")))
    }
    
    @Test func openPauseLastsForever() {
        #expect(PausePeriod(start: Fixture.day("2026-03-01")).contains(Fixture.day("2030-01-01")))
    }
    
    @Test func togglingPauseOpensAndClosesAPeriod() {
        var payment = Fixture.payment()
        payment.togglePause(today: Fixture.day("2026-03-01"))
        
        #expect(payment.isArchived)
        #expect(payment.pauses == [PausePeriod(start: Fixture.day("2026-03-01"))])
        
        payment.togglePause(today: Fixture.day("2026-03-20"))
        
        #expect(!payment.isArchived)
        #expect(payment.pauses == [PausePeriod(start: Fixture.day("2026-03-01"), end: Fixture.day("2026-03-20"))])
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

struct CoderTests {
    @Test func pausesRoundTrip() {
        let coder = PauseCoder()
        let pauses = [
            PausePeriod(start: Fixture.day("2026-03-01"), end: Fixture.day("2026-03-10")),
            PausePeriod(start: Fixture.day("2026-04-01"))
        ]
        let text = coder.text(from: pauses)
        
        #expect(text == "2026-03-01/2026-03-10;2026-04-01/")
        #expect(coder.pauses(from: text) == pauses)
        #expect(coder.pauses(from: "garbage;2026-13-45").isEmpty)
    }
    
    @Test func pastPricesRoundTrip() {
        let coder = PastPriceCoder()
        let prices = [
            PastPrice(amount: Decimal(string: "12.5"), end: Fixture.day("2026-03-01")),
            PastPrice(amount: nil, end: Fixture.day("2026-04-01"))
        ]
        let text = coder.text(from: prices)
        
        #expect(text == "12.5/2026-03-01;/2026-04-01")
        #expect(coder.prices(from: text) == prices)
        #expect(coder.prices(from: "abc/2026-03-01").isEmpty)
    }
    
    @Test func paidAmountsRoundTripSortedByDay() {
        let coder = PaidAmountCoder()
        let amounts: [String: Decimal] = ["2026-03-01": Decimal(string: "12.5")!, "2026-02-01": 10]
        let text = coder.text(from: amounts)
        
        #expect(text == "2026-02-01=10;2026-03-01=12.5")
        #expect(coder.amounts(from: text) == amounts)
        #expect(coder.amounts(from: "2026-02-01=1;2026-02-01=2") == ["2026-02-01": 2])
    }
}

struct QAHistoryTests {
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

@MainActor
struct QATimeZoneTests {
    @Test(.enabled(if: ProcessInfo.processInfo.environment["QA_TZ"] != nil))
    func paymentSavedAfterFlyingWestKeepsItsDays() throws {
        let original = NSTimeZone.default
        defer { NSTimeZone.default = original }
        
        NSTimeZone.default = try #require(TimeZone(identifier: "Europe/Moscow"))
        let stack = CoreDataStack(storeURL: URL(fileURLWithPath: "/dev/null"))
        let first = try #require(Calendar.zazuna.date(fromDay: "2026-01-15"))
        try PaymentStore(stack: stack).save(Payment(name: "Netflix", amount: 100, currencyCode: "RUB", firstBillDate: first))
        let store = PaymentStore(stack: stack)
        
        NSTimeZone.default = try #require(TimeZone(identifier: "America/New_York"))
        NotificationCenter.default.post(name: .NSSystemTimeZoneDidChange, object: nil)
        #expect(Calendar.zazuna.timeZone.identifier == "America/New_York")
        var loaded = try #require(store.payments.first)
        
        #expect(Calendar.zazuna.dayString(from: loaded.firstBillDate) == "2026-01-15")
        
        loaded.togglePause(today: .now)
        try store.save(loaded)
        let reloaded = try #require(PaymentStore(stack: stack).payments.first)
        
        #expect(Calendar.zazuna.dayString(from: reloaded.firstBillDate) == "2026-01-15")
    }
    
    @Test(.enabled(if: ProcessInfo.processInfo.environment["QA_TZ"] != nil))
    func monthsKeepTheirRecordsAfterFlyingAcrossTheWorld() throws {
        let original = NSTimeZone.default
        defer { NSTimeZone.default = original }
        
        NSTimeZone.default = try #require(TimeZone(identifier: "Asia/Tokyo"))
        let stack = CoreDataStack(storeURL: URL(fileURLWithPath: "/dev/null"))
        let spends = SpendStore(stack: stack, kind: .spending)
        let incomes = SpendStore(stack: stack, kind: .income)
        let payments = PaymentStore(stack: stack)
        try spends.save(Spend(amount: 300, currencyCode: "RUB", day: try #require(Calendar.zazuna.date(fromDay: "2026-10-31"))))
        try spends.save(Spend(amount: 200, currencyCode: "RUB", day: try #require(Calendar.zazuna.date(fromDay: "2026-11-01"))))
        try incomes.save(Spend(kind: .income, amount: 5_000, currencyCode: "RUB", day: try #require(Calendar.zazuna.date(fromDay: "2026-11-30"))))
        var payment = Payment(name: "Netflix", amount: 100, currencyCode: "RUB", firstBillDate: try #require(Calendar.zazuna.date(fromDay: "2026-10-01")))
        payment.createdAt = try #require(Calendar.zazuna.date(fromDay: "2026-10-15"))
        payment.setPaidAmount(120, on: try #require(Calendar.zazuna.date(fromDay: "2026-11-01")))
        try payments.save(payment)
        
        let months = {
            CashflowCalculator(calendar: .zazuna).months(
                payments: payments.payments,
                spends: spends.allSpends(),
                incomes: incomes.allSpends(),
                categories: [],
                today: Calendar.zazuna.date(fromDay: "2026-11-30")!,
                baseCode: "RUB",
                convert: Fixture.sameCurrency
            ).map { [Calendar.zazuna.dayString(from: $0.start), "\($0.outgoing.amount)", "\($0.income.amount)"] }
        }
        let inTokyo = months()
        
        NSTimeZone.default = try #require(TimeZone(identifier: "Pacific/Honolulu"))
        NotificationCenter.default.post(name: .NSSystemTimeZoneDidChange, object: nil)
        let inHonolulu = months()
        
        #expect(inTokyo == [["2026-10-01", "400", "0"], ["2026-11-01", "320", "5000"]])
        #expect(inHonolulu == inTokyo)
    }
}

struct CoderEdgeQATests {
    @Test func emptyTextsGiveNothingAndNothingGivesEmptyTexts() {
        #expect(PauseCoder().pauses(from: "").isEmpty)
        #expect(PastPriceCoder().prices(from: "").isEmpty)
        #expect(PaidAmountCoder().amounts(from: "").isEmpty)
        #expect(PauseCoder().text(from: []) == "")
        #expect(PastPriceCoder().text(from: []) == "")
        #expect(PaidAmountCoder().text(from: [:]) == "")
    }
    
    @Test func brokenPartsAreSkippedAndTheRestIsKept() {
        let pauses = PauseCoder().pauses(from: ";2026-03-01/;/2026-04-01;2026-05-01;2026-06-01/2026-06-10/x;2026-07-01/2026-07-05")
        #expect(pauses == [
            PausePeriod(start: Fixture.day("2026-03-01")),
            PausePeriod(start: Fixture.day("2026-07-01"), end: Fixture.day("2026-07-05"))
        ])
        
        let prices = PastPriceCoder().prices(from: "10/2026-01-01;;x/2026-02-01;5/;7/2026-03-01/9;/2026-04-01")
        #expect(prices == [
            PastPrice(amount: 10, end: Fixture.day("2026-01-01")),
            PastPrice(amount: nil, end: Fixture.day("2026-04-01"))
        ])
        
        let paid = PaidAmountCoder().amounts(from: "2026-01-15=100;broken;=5;2026-02-15=;2026-03-15=1=2;2026-04-15=0")
        let hundred: Decimal = 100
        let zero: Decimal = 0
        #expect(paid == ["2026-01-15": hundred, "2026-04-15": zero])
    }
    
    @Test func amountsDoNotDependOnTheDeviceLanguage() {
        let amounts: [String: Decimal] = ["2026-01-15": Decimal(string: "1234567.89")!, "2026-02-15": Decimal(string: "0.07")!]
        let text = PaidAmountCoder().text(from: amounts)
        
        #expect(text == "2026-01-15=1234567.89;2026-02-15=0.07")
        #expect(PaidAmountCoder().amounts(from: text) == amounts)
        #expect(PastPriceCoder().text(from: [PastPrice(amount: Decimal(string: "1234.5"), end: Fixture.day("2026-01-01"))]) == "1234.5/2026-01-01")
    }
}
