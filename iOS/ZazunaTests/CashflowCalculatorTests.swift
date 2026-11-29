//
//  CashflowCalculatorTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

struct CashflowCalculatorTests {
    private let calculator = CashflowCalculator(calendar: Fixture.calendar)
    private let balance = MonthBalanceCalculator(calendar: Fixture.calendar)
    private let today = Fixture.day("2026-11-27")
    
    private func payment(
        _ amount: Decimal? = 1_000,
        kind: PaymentKind = .subscription,
        code: String = "RUB",
        cycle: BillingCycle = .monthly,
        first: String = "2026-01-10",
        created: String = "2026-01-01",
        categoryID: UUID? = nil
    ) -> Payment {
        var payment = Fixture.payment(kind: kind, amount: amount, code: code, cycle: cycle, first: first)
        payment.createdAt = Fixture.day(created)
        payment.categoryID = categoryID
        return payment
    }
    
    private func months(
        payments: [Payment] = [],
        spends: [Spend] = [],
        incomes: [Spend] = [],
        categories: [PaymentCategory] = [],
        today: Date? = nil,
        convert: CashflowCalculator.Conversion = { Fixture.exchange($0, $1, "RUB") }
    ) -> [FlowMonth] {
        calculator.months(
            payments: payments,
            spends: spends,
            incomes: incomes,
            categories: categories,
            today: today ?? self.today,
            baseCode: "RUB",
            convert: convert
        )
    }
    
    private func inMonth(_ records: [Spend], of month: Date) -> [Spend] {
        records.filter { Fixture.calendar.isDate($0.day, equalTo: month, toGranularity: .month) }
    }
    
    @Test func everyMonthMatchesTheMonthBalance() {
        var paused = payment(500, kind: .expense, first: "2026-02-05")
        paused.pauses = [PausePeriod(start: Fixture.day("2026-06-01"), end: Fixture.day("2026-08-01"))]
        var paid = payment(300, first: "2026-03-15")
        paid.setPaidAmount(450, on: Fixture.day("2026-05-15"))
        var repriced = payment(200, kind: .expense, first: "2026-01-20")
        repriced.pastPrices = [PastPrice(amount: 150, end: Fixture.day("2026-07-01"))]
        let payments = [
            payment(1_000), paused, paid, repriced,
            payment(nil, first: "2026-04-01"),
            payment(10, code: "USD", first: "2026-02-02"),
            payment(70, code: "ZZZ", first: "2026-09-09"),
            payment(700, first: "2026-01-28")
        ]
        var snapshot = Fixture.record(.spending, 100, on: "2026-05-05", code: "USD")
        snapshot.baseAmount = 9_500
        snapshot.baseCode = "RUB"
        var foreign = Fixture.record(.spending, 100, on: "2026-06-06", code: "USD")
        foreign.baseAmount = 92
        foreign.baseCode = "EUR"
        let spends = [
            snapshot, foreign,
            Fixture.record(.spending, 1_200, on: "2026-03-31"),
            Fixture.record(.spending, 5, on: "2026-10-10", code: "ZZZ"),
            Fixture.record(.spending, 640, on: "2026-11-27")
        ]
        let incomes = [
            Fixture.record(.income, 90_000, on: "2026-02-05"),
            Fixture.record(.income, 1_000, on: "2026-08-01", code: "EUR"),
            Fixture.record(.income, 3, on: "2026-09-30", code: "ZZZ"),
            Fixture.record(.income, 12_000, on: "2026-11-05")
        ]
        let result = months(payments: payments, spends: spends, incomes: incomes)
        
        #expect(result.count == 11)
        
        for month in result {
            let convert: CashflowCalculator.Conversion = { Fixture.exchange($0, $1, "RUB") }
            let income = SpendCalculator().summary(of: inMonth(incomes, of: month.start), baseCode: "RUB", convert: convert)
            let outgoing = balance.outgoing(
                payments: payments,
                spends: inMonth(spends, of: month.start),
                inMonthOf: month.start,
                today: today,
                baseCode: "RUB",
                convert: convert
            )
            
            #expect(month.income == income)
            #expect(month.outgoing == outgoing)
            #expect(month.amount { $0.kind != .income } == month.outgoing.amount)
            #expect(month.amount { $0.kind == .income } == month.income.amount)
        }
        
        let may: Decimal = 1_000 + 500 + 450 + 150 + 900 + 700 + 9_500
        let june: Decimal = 1_000 + 300 + 150 + 900 + 700 + 9_000
        let july: Decimal = 1_000 + 300 + 200 + 900 + 700
        
        #expect(result[4].outgoing.amount == may)
        #expect(result[5].outgoing.amount == june)
        #expect(result[6].outgoing.amount == july)
        #expect(result[4].outgoing.unpricedCount == 1)
    }
    
    @Test func currentMonthStopsAtTodayAndTheFutureIsNotDrawn() {
        let result = months(
            payments: [payment(700, first: "2026-01-28"), payment(100, first: "2026-01-27")],
            spends: [Fixture.record(.spending, 50, on: "2026-12-03")]
        )
        
        #expect(result.last?.start == Fixture.day("2026-11-01"))
        #expect(result.last?.outgoing.amount == 100)
        #expect(result.dropLast().allSatisfy { $0.outgoing.amount == 800 })
        let total: Decimal = 8_100
        
        #expect(result.reduce(0) { $0 + $1.outgoing.amount } == total)
    }
    
    @Test func historyStartsWithTheFirstChargeOrTheFirstRecord() {
        let old = payment(100, first: "2019-05-01", created: "2026-09-15")
        let late = payment(100, first: "2026-10-01", created: "2026-01-01")
        
        #expect(months(payments: [old]).first?.start == Fixture.day("2019-05-01"))
        #expect(months(payments: [old]).first?.outgoing.amount == 100)
        #expect(months(payments: [old]).count == 91)
        #expect(months(payments: [late]).map(\.start) == Fixture.days("2026-10-01", "2026-11-01"))
        #expect(months(payments: [late], spends: [Fixture.record(.spending, on: "2026-03-10")]).first?.start == Fixture.day("2026-03-01"))
        #expect(months(payments: [late], incomes: [Fixture.record(.income, on: "2025-12-31")]).first?.start == Fixture.day("2025-12-01"))
        #expect(months(payments: [payment(100, first: "2026-12-15")]).isEmpty)
        #expect(months().isEmpty)
        #expect(months(spends: [Fixture.record(.spending, on: "2026-12-01")]).isEmpty)
    }
    
    @Test func monthsSplitExactlyAcrossTheNewYearAndEmptyMonthsAreZero() {
        let result = months(
            spends: [
                Fixture.record(.spending, 9, on: "2025-10-15"),
                Fixture.record(.spending, 100, on: "2025-12-31"),
                Fixture.record(.spending, 200, on: "2026-01-01")
            ],
            incomes: [Fixture.record(.income, 50, on: "2026-02-28"), Fixture.record(.income, 70, on: "2026-03-01")],
            today: Fixture.day("2026-03-05")
        )
        
        #expect(result.map(\.start) == Fixture.days("2025-10-01", "2025-11-01", "2025-12-01", "2026-01-01", "2026-02-01", "2026-03-01"))
        #expect(result.map(\.outgoing.amount) == [9, 0, 100, 200, 0, 0])
        #expect(result.map(\.income.amount) == [0, 0, 0, 0, 50, 70])
        #expect(result[1].amounts.isEmpty)
    }
    
    @Test func breakdownKeepsKindsAndCategoriesAndForeignCategoriesBecomeOther() throws {
        let music = PaymentCategory(customName: "Музыка", kind: .subscription, sortOrder: 0)
        let cafe = PaymentCategory(customName: "Кафе", kind: .spending, sortOrder: 0)
        let salary = PaymentCategory(customName: "Зарплата", kind: .income, sortOrder: 0)
        let categories = [music, cafe, salary]
        let result = months(
            payments: [
                payment(300, categoryID: music.id),
                payment(200, kind: .expense, categoryID: music.id),
                payment(100, categoryID: cafe.id)
            ],
            spends: [
                Fixture.record(.spending, 40, on: "2026-11-02", categoryID: cafe.id),
                Fixture.record(.spending, 60, on: "2026-11-03", categoryID: salary.id)
            ],
            incomes: [
                Fixture.record(.income, 900, on: "2026-11-04", categoryID: salary.id),
                Fixture.record(.income, 5, on: "2026-11-05", categoryID: cafe.id)
            ],
            categories: categories
        )
        let november = try #require(result.last)
        
        #expect(november.amounts == [
            FlowKey(kind: .subscription, categoryID: music.id): 300,
            FlowKey(kind: .subscription, categoryID: nil): 100,
            FlowKey(kind: .expense, categoryID: nil): 200,
            FlowKey(kind: .spending, categoryID: cafe.id): 40,
            FlowKey(kind: .spending, categoryID: nil): 60,
            FlowKey(kind: .income, categoryID: salary.id): 900,
            FlowKey(kind: .income, categoryID: nil): 5
        ])
        #expect(november.amount { $0.kind == .subscription || $0.kind == .expense } == 600)
        #expect(november.outgoing.amount == 700)
        #expect(november.income.amount == 905)
    }
    
    @Test func incomeAndSpendingNeverMix() throws {
        let result = months(
            spends: [Fixture.record(.spending, 300, on: "2026-11-02")],
            incomes: [Fixture.record(.income, 1_000, on: "2026-11-03")]
        )
        let november = try #require(result.last)
        
        #expect(november.income.amount == 1_000)
        #expect(november.outgoing.amount == 300)
        #expect(november.amounts.keys.map(\.kind).sorted { $0.rawValue < $1.rawValue } == [.income, .spending])
        #expect(november.income.amount - november.outgoing.amount == 700)
    }
    
    @Test func omittedItemsAreCountedOncePerPeriod() {
        let result = months(
            payments: [payment(70, code: "ZZZ", first: "2026-09-09", created: "2026-09-01"), payment(nil, first: "2026-09-01", created: "2026-09-01")],
            spends: [Fixture.record(.spending, 5, on: "2026-10-10", code: "ZZZ")]
        )
        
        #expect(result.map(\.outgoing.excludedCount) == [1, 2, 1])
        #expect(result.map(\.outgoing.unpricedCount) == [1, 1, 1])
        #expect(calculator.omitted(in: result[...]) == CostSummary(excludedCount: 2, unpricedCount: 1))
        #expect(calculator.omitted(in: result[2...]) == CostSummary(excludedCount: 1, unpricedCount: 1))
    }
    
    @Test func seriesForFiveYearsIsFastEnough() {
        let start = Fixture.day("2021-12-01")
        let cycles: [BillingCycle] = [.monthly, .weekly, .quarterly, .yearly, .biweekly]
        let payments = (0..<100).map { index in
            var payment = payment(Decimal(100 + index), kind: index.isMultiple(of: 2) ? .subscription : .expense, cycle: cycles[index % cycles.count])
            payment.firstBillDate = Fixture.calendar.date(byAdding: .day, value: index * 3, to: start)!
            payment.createdAt = start
            if index.isMultiple(of: 7) {
                payment.setPaidAmount(1, on: payment.firstBillDate)
            }
            return payment
        }
        let records = (0..<3_000).map { index in
            Fixture.record(index.isMultiple(of: 4) ? .income : .spending, Decimal(index % 500 + 1), on: Fixture.calendar.dayString(
                from: Fixture.calendar.date(byAdding: .hour, value: index * 14, to: start)!
            ))
        }
        let clock = ContinuousClock()
        var result: [FlowMonth] = []
        
        let duration = clock.measure {
            result = months(
                payments: payments,
                spends: records.filter { $0.kind == .spending },
                incomes: records.filter { $0.kind == .income }
            )
        }
        
        print("Cashflow series: \(payments.count) payments × \(result.count) months, \(records.count) records — \(duration)")
        #expect(result.count == 60)
        #expect(duration < .seconds(3))
    }
}

@MainActor
struct KeyedCacheTests {
    @Test func valueIsRebuiltOnlyWhenTheKeyChanges() {
        let cache = KeyedCache<Int>()
        var builds = 0
        let make = { () -> Int in
            builds += 1
            return builds
        }
        
        #expect(cache.value(for: [1, "RUB"], make: make) == 1)
        #expect(cache.value(for: [1, "RUB"], make: make) == 1)
        #expect(cache.value(for: [2, "RUB"], make: make) == 2)
        #expect(cache.value(for: [2, "USD"], make: make) == 3)
        #expect(builds == 3)
    }
}

struct CashflowQATests {
    private let calculator = CashflowCalculator(calendar: Fixture.calendar)
    private let balance = MonthBalanceCalculator(calendar: Fixture.calendar)
    private let toRub: CashflowCalculator.Conversion = { Fixture.exchange($0, $1, "RUB") }
    
    private func payment(
        _ amount: Decimal?,
        kind: PaymentKind = .subscription,
        code: String = "RUB",
        cycle: BillingCycle = .monthly,
        first: String,
        last: String? = nil,
        created: String = "2026-01-01",
        categoryID: UUID? = nil
    ) -> Payment {
        var payment = Fixture.payment(kind: kind, amount: amount, code: code, cycle: cycle, first: first, last: last)
        payment.createdAt = Fixture.day(created)
        payment.categoryID = categoryID
        return payment
    }
    
    private func months(
        payments: [Payment] = [],
        spends: [Spend] = [],
        incomes: [Spend] = [],
        categories: [PaymentCategory] = [],
        today: String,
        baseCode: String = "RUB",
        convert: CashflowCalculator.Conversion? = nil
    ) -> [FlowMonth] {
        calculator.months(
            payments: payments,
            spends: spends,
            incomes: incomes,
            categories: categories,
            today: Fixture.day(today),
            baseCode: baseCode,
            convert: convert ?? toRub
        )
    }
    
    private func inMonth(_ records: [Spend], of month: Date) -> [Spend] {
        records.filter { Fixture.calendar.isDate($0.day, equalTo: month, toGranularity: .month) }
    }
    
    private func scenario() -> (payments: [Payment], spends: [Spend], incomes: [Spend]) {
        var endOfMonth = payment(400, kind: .expense, first: "2026-01-31")
        endOfMonth.setPaidAmount(999, on: Fixture.day("2026-12-31"))
        endOfMonth.pastPrices = [PastPrice(amount: 350, end: Fixture.day("2026-04-01"))]
        var stopped = payment(800, first: "2026-02-01")
        stopped.pauses = [PausePeriod(start: Fixture.day("2026-09-15"))]
        stopped.isArchived = true
        var resumed = payment(250, kind: .expense, first: "2026-02-03")
        resumed.pauses = [PausePeriod(start: Fixture.day("2026-10-01"), end: Fixture.day("2026-12-01"))]
        
        let payments = [
            payment(50, cycle: .weekly, first: "2026-10-03"),
            payment(70, cycle: .biweekly, first: "2026-09-30"),
            payment(3, cycle: .daily, first: "2026-12-20", last: "2027-01-05"),
            payment(900, kind: .expense, cycle: .quarterly, first: "2026-11-30"),
            payment(1_200, cycle: .semiannual, first: "2026-08-31"),
            payment(5_000, kind: .expense, cycle: .yearly, first: "2024-02-29"),
            endOfMonth, stopped, resumed,
            payment(600, first: "2026-03-10", last: "2026-10-10"),
            payment(100, first: "2027-03-01"),
            payment(77, first: "2026-11-15", created: "2025-06-20"),
            payment(nil, first: "2026-06-05"),
            payment(10, code: "USD", first: "2026-05-05"),
            payment(70, code: "ZZZ", first: "2026-09-09")
        ]
        let spends = [
            Fixture.record(.spending, Decimal(string: "0.01")!, on: "2026-12-31"),
            Fixture.record(.spending, 120, on: "2027-01-01"),
            Fixture.record(.spending, 5, on: "2027-01-01", code: "ZZZ"),
            Fixture.record(.spending, 44, on: "2028-02-29")
        ]
        let incomes = [
            Fixture.record(.income, 100_000, on: "2026-12-25"),
            Fixture.record(.income, 10, on: "2027-01-01", code: "EUR"),
            Fixture.record(.income, 7, on: "2028-02-29", code: "ZZZ")
        ]
        return (payments, spends, incomes)
    }
    
    @Test(arguments: ["2026-12-31", "2027-01-01", "2028-02-29", "2026-11-30"])
    func everyCycleMatchesTheMonthBalanceAroundYearEndAndLeapDay(today: String) throws {
        let data = scenario()
        let result = months(payments: data.payments, spends: data.spends, incomes: data.incomes, today: today)
        let day = Fixture.day(today)
        
        #expect(result.first?.start == Fixture.day("2024-02-01"))
        #expect(result.last.map { Fixture.calendar.isDate($0.start, equalTo: day, toGranularity: .month) } == true)
        #expect(zip(result, result.dropFirst()).allSatisfy { Fixture.calendar.dateComponents([.month], from: $0.start, to: $1.start).month == 1 })
        
        for month in result {
            let income = SpendCalculator().summary(of: inMonth(data.incomes, of: month.start).filter { $0.day <= day }, baseCode: "RUB", convert: toRub)
            let outgoing = balance.outgoing(
                payments: data.payments,
                spends: inMonth(data.spends, of: month.start).filter { $0.day <= day },
                inMonthOf: month.start,
                today: day,
                baseCode: "RUB",
                convert: toRub
            )
            
            #expect(month.income == income, "income \(month.start)")
            #expect(month.outgoing == outgoing, "outgoing \(month.start)")
            #expect(month.amount { $0.kind != .income } == month.outgoing.amount)
            #expect(month.amount { $0.kind == .income } == month.income.amount)
        }
    }
    
    @Test func lastDayOfTheYearCountsTodayAndTheDailyTailStopsAtTheEndDate() throws {
        let data = scenario()
        let december = try #require(months(payments: data.payments, spends: data.spends, incomes: data.incomes, today: "2026-12-31").last)
        let january = try #require(months(payments: data.payments, spends: data.spends, incomes: data.incomes, today: "2027-01-01").last)
        
        #expect(december.start == Fixture.day("2026-12-01"))
        #expect(december.amounts[FlowKey(kind: .expense, categoryID: nil)].map { $0 >= 999 } == true)
        #expect(january.start == Fixture.day("2027-01-01"))
        let expected: Decimal = 3 + 120
        #expect(january.outgoing.amount == expected)
        #expect(january.income.amount == Fixture.exchange(10, "EUR", "RUB"))
    }
    
    @Test func onlyIncomeOnlyOutflowZeroAndMinus() throws {
        let onlyIncome = try #require(months(incomes: [Fixture.record(.income, 5_000, on: "2026-11-03")], today: "2026-11-27").last)
        let onlyOutflow = try #require(months(spends: [Fixture.record(.spending, 700, on: "2026-11-03")], today: "2026-11-27").last)
        let even = try #require(months(spends: [Fixture.record(.spending, 700, on: "2026-11-03")], incomes: [Fixture.record(.income, 700, on: "2026-11-04")], today: "2026-11-27").last)
        
        #expect(onlyIncome.income.amount == 5_000 && onlyIncome.outgoing == CostSummary())
        #expect(onlyOutflow.outgoing.amount == 700 && onlyOutflow.income == CostSummary())
        #expect(even.income.amount == even.outgoing.amount)
    }
    
    @Test func hugeAmountsAndKopecksStayExact() throws {
        let trillion = Decimal(string: "1000000000000")!
        let kopeck = Decimal(string: "0.01")!
        let result = months(
            payments: [payment(trillion, first: "2026-01-10")],
            spends: [Fixture.record(.spending, kopeck, on: "2026-11-01"), Fixture.record(.spending, kopeck, on: "2026-11-02"), Fixture.record(.spending, kopeck, on: "2026-11-27")],
            incomes: [Fixture.record(.income, trillion * 2, on: "2026-11-05")],
            today: "2026-11-27"
        )
        let november = try #require(result.last)
        
        #expect(november.outgoing.amount == trillion + Decimal(string: "0.03")!)
        #expect(november.income.amount - november.outgoing.amount == trillion - Decimal(string: "0.03")!)
        #expect(calculator.total(of: result[...]) { $0.outgoing.amount } == trillion * 11 + Decimal(string: "0.03")!)
        #expect(november.income.amount == trillion * 2)
    }
    
    @Test func historyStartingMidWindowIsPaddedWithEmptyMonthsOnScreen() {
        let result = months(
            spends: [Fixture.record(.spending, 300, on: "2026-09-10"), Fixture.record(.spending, 100, on: "2026-10-10"), Fixture.record(.spending, 50, on: "2026-11-02")],
            today: "2026-11-27"
        )
        let current = calculator.number(of: Fixture.day("2026-11-27"))
        let shown = calculator.months(in: calculator.span(of: .halfYear, custom: MonthSpan(first: current, last: current), page: 0, current: current), of: result)
        
        #expect(result.map(\.start) == Fixture.days("2026-09-01", "2026-10-01", "2026-11-01"))
        #expect(shown.map(\.start) == Fixture.days("2026-06-01", "2026-07-01", "2026-08-01", "2026-09-01", "2026-10-01", "2026-11-01"))
        #expect(shown.map(\.outgoing.amount) == [0, 0, 0, 300, 100, 50])
    }
    
    @Test func creationDateAddsNoEmptyMonthsBeforeTheFirstCharge() {
        let result = months(payments: [payment(600, first: "2026-10-15", created: "2026-05-20")], today: "2026-11-27")
        
        #expect(result.map(\.start) == Fixture.days("2026-10-01", "2026-11-01"))
        #expect(result.map(\.outgoing.amount) == [600, 600])
    }
    
    @Test func paymentAddedLaterShowsItsEarlierChargesWithoutOtherRecords() {
        let backdated = payment(799, first: "2026-03-15", created: "2026-11-28")
        let result = months(payments: [backdated], today: "2026-11-28")
        
        #expect(result.first?.start == Fixture.day("2026-03-01"))
        #expect(result.map(\.outgoing.amount) == Array(repeating: Decimal(799), count: 9))
    }
    
    @Test func deletedAndForeignCategoriesFallIntoOther() throws {
        let cafe = PaymentCategory(customName: "Кафе", kind: .spending, sortOrder: 0)
        let gone = UUID()
        let november = try #require(months(
            payments: [payment(300, first: "2026-11-02", categoryID: gone)],
            spends: [Fixture.record(.spending, 40, on: "2026-11-02", categoryID: gone), Fixture.record(.spending, 60, on: "2026-11-03", categoryID: cafe.id)],
            incomes: [Fixture.record(.income, 900, on: "2026-11-04", categoryID: cafe.id)],
            categories: [cafe],
            today: "2026-11-27"
        ).last)
        
        #expect(november.amounts == [
            FlowKey(kind: .subscription, categoryID: nil): 300,
            FlowKey(kind: .spending, categoryID: nil): 40,
            FlowKey(kind: .spending, categoryID: cafe.id): 60,
            FlowKey(kind: .income, categoryID: nil): 900
        ])
    }
    
    @Test func changingTheBaseCurrencyWithoutRatesExcludesOldSnapshotsOnce() {
        var snapshot = Fixture.record(.spending, 100, on: "2026-10-05", code: "USD")
        snapshot.baseAmount = 9_000
        snapshot.baseCode = "RUB"
        var other = Fixture.record(.spending, 100, on: "2026-11-05", code: "USD")
        other.baseAmount = 9_100
        other.baseCode = "RUB"
        let rub = Fixture.record(.spending, 500, on: "2026-11-06")
        let noRates: CashflowCalculator.Conversion = { amount, code in code == "EUR" ? amount : nil }
        
        let inRubles = months(spends: [snapshot, other, rub], today: "2026-11-27", convert: noRates)
        let inEuro = months(spends: [snapshot, other, rub], today: "2026-11-27", baseCode: "EUR", convert: noRates)
        
        #expect(inRubles.map(\.outgoing.amount) == [9_000, 9_600])
        #expect(calculator.omitted(in: inRubles[...]) == CostSummary())
        #expect(inEuro.map(\.outgoing.amount) == [0, 0])
        #expect(inEuro.map(\.outgoing.excludedCount) == [1, 2])
        #expect(calculator.omitted(in: inEuro[...]) == CostSummary(excludedCount: 3))
        #expect(inEuro.allSatisfy { $0.amounts.isEmpty })
    }
    
    @Test func noRatePaymentIsCountedOncePerPeriodNotPerCharge() {
        let weekly = payment(10, code: "ZZZ", cycle: .weekly, first: "2026-09-01", created: "2026-09-01")
        let result = months(payments: [weekly], today: "2026-11-27")
        
        #expect(result.map(\.outgoing.excludedCount) == [1, 1, 1])
        #expect(calculator.omitted(in: result[...]).excludedCount == 1)
        #expect(result.allSatisfy { $0.outgoing.amount == 0 && $0.amounts.isEmpty })
    }
}

@MainActor
struct KeyedCacheQATests {
    @Test func samedayKeepsTheValueAndTheNextDayRebuildsIt() {
        let cache = KeyedCache<[FlowMonth]>()
        var builds = 0
        let make = { () -> [FlowMonth] in
            builds += 1
            return []
        }
        let morning = Fixture.calendar.date(byAdding: .hour, value: 8, to: Fixture.day("2026-11-27"))!
        let night = Fixture.calendar.date(byAdding: .minute, value: 23 * 60 + 59, to: Fixture.day("2026-11-27"))!
        let tomorrow = Fixture.calendar.date(byAdding: .minute, value: 1, to: night)!
        let key = { (date: Date, revision: Int) -> [AnyHashable] in [revision, "RUB", Fixture.calendar.startOfDay(for: date)] }
        
        _ = cache.value(for: key(morning, 0), make: make)
        _ = cache.value(for: key(night, 0), make: make)
        #expect(builds == 1)
        
        _ = cache.value(for: key(tomorrow, 0), make: make)
        #expect(builds == 2)
        
        _ = cache.value(for: key(tomorrow, 1), make: make)
        _ = cache.value(for: key(tomorrow, 1), make: make)
        #expect(builds == 3)
    }
    
    @Test func emptyValueIsStillCached() {
        let cache = KeyedCache<[Int]>()
        var builds = 0
        
        _ = cache.value(for: [1]) { builds += 1; return [] }
        _ = cache.value(for: [1]) { builds += 1; return [] }
        
        #expect(builds == 1)
    }
}

struct QAFlowsCashflowTests {
    private let calculator = CashflowCalculator(calendar: Fixture.calendar)
    
    @Test func earlyReceiptCountsInTheMonthItArrived() throws {
        let salary = Fixture.plan(first: "2026-09-05")
        let early = Fixture.record(.income, 90_000, on: "2026-10-31", plan: salary, planDay: "2026-11-05", planAmount: 90_000)
        let today = Fixture.day("2026-11-27")
        let months = calculator.months(payments: [], spends: [], incomes: [early], categories: [], today: today, baseCode: "RUB", convert: Fixture.sameCurrency)
        
        #expect(months.map(\.income.amount) == [90_000, 0])
    }
    
    @Test func monthInProgressCountsInTheTotal() {
        let today = Fixture.day("2026-11-27")
        let spends = [
            Fixture.record(.spending, 1_000, on: "2026-09-10"),
            Fixture.record(.spending, 3_000, on: "2026-10-10"),
            Fixture.record(.spending, 50_000, on: "2026-11-10")
        ]
        let months = calculator.months(payments: [], spends: spends, incomes: [], categories: [], today: today, baseCode: "RUB", convert: Fixture.sameCurrency)
        
        #expect(calculator.total(of: months[...]) { $0.outgoing.amount } == 54_000)
    }
}
