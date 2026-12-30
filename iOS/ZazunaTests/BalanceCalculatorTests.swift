//
//  BalanceCalculatorTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

struct BalanceCalculatorTests {
    private let calculator = BalanceCalculator(calendar: Fixture.calendar)
    private let today = Fixture.day("2026-11-20")
    private let salary = Fixture.plan("Зарплата", amount: 90_000, first: "2026-09-05")
    
    private var toRubles: BalanceCalculator.Conversion {
        { Fixture.exchange($0, $1, "RUB") }
    }
    
    private func record(_ amount: Decimal, _ day: String, _ hour: Double = 9, code: String = "RUB", id: UUID = UUID()) -> BalanceRecord {
        BalanceRecord(id: id, amount: amount, currencyCode: code, now: Fixture.moment(day, hour), calendar: Fixture.calendar)
    }
    
    private func spend(_ amount: Decimal, _ day: String, created: Date? = nil, code: String = "RUB") -> Spend {
        var spend = Fixture.record(.spending, amount, on: day, code: code)
        spend.createdAt = created ?? Fixture.moment(day, 12)
        return spend
    }
    
    private func income(_ amount: Decimal, _ day: String, created: Date? = nil, code: String = "RUB") -> Spend {
        var income = Fixture.record(.income, amount, on: day, code: code)
        income.createdAt = created ?? Fixture.moment(day, 12)
        return income
    }
    
    private func receipt(_ amount: Decimal = 90_000, planned planDay: String, marked day: String, at hour: Double, plan: IncomePlan? = nil) -> Spend {
        var receipt = Fixture.record(.income, amount, on: day, plan: plan ?? salary, planDay: planDay, planAmount: amount)
        receipt.createdAt = Fixture.moment(day, hour)
        return receipt
    }
    
    private func payment(
        _ amount: Decimal?,
        first: String,
        kind: PaymentKind = .subscription,
        code: String = "RUB",
        cycle: BillingCycle = .monthly,
        last: String? = nil
    ) -> Payment {
        Fixture.payment(kind: kind, amount: amount, code: code, cycle: cycle, first: first, last: last)
    }
    
    private func marked(_ payment: Payment, _ amount: Decimal, on day: String, at moment: Date?) -> Payment {
        var payment = payment
        payment.paidAmounts[day] = amount
        payment.markedAt[day] = moment
        return payment
    }
    
    private func balance(_ amount: Decimal?, excluded: Int = 0) -> BalanceSummary {
        BalanceSummary(amount: amount, excludedCount: excluded)
    }
    
    private func shift(_ amount: Decimal, after record: BalanceRecord, code: String = "RUB", item: UUID = UUID()) -> BalanceRecord {
        BalanceRecord(id: .shift(of: item, after: record.id), amount: amount, currencyCode: code, day: record.day, createdAt: record.createdAt.addingTimeInterval(1))
    }
    
    private func shifts(deleting payment: Payment, records: [BalanceRecord], added: [Payment] = [], now: Date) -> [BalanceShift] {
        calculator.shifts(of: payment.id, records: records, removed: BalanceItems(payments: [payment]), added: BalanceItems(payments: added), now: now, baseCode: "RUB", convert: toRubles)
    }
    
    private func rentHistory() -> (start: BalanceRecord, october: BalanceRecord, november: BalanceRecord, spends: [Spend], rent: Payment) {
        (
            record(100_000, "2026-10-01"),
            record(69_000, "2026-10-20"),
            record(39_000, "2026-11-10"),
            [spend(500, "2026-10-10")],
            marked(payment(30_000, first: "2026-01-03", kind: .expense), 31_000, on: "2026-11-03", at: Fixture.moment("2026-11-03", 10))
        )
    }
    
    private func summary(
        _ records: [BalanceRecord],
        shifts: [BalanceRecord] = [],
        payments: [Payment] = [],
        spends: [Spend] = [],
        incomes: [Spend] = [],
        today: Date? = nil,
        baseCode: String = "RUB",
        convert: BalanceCalculator.Conversion? = nil
    ) -> BalanceSummary? {
        calculator.summary(
            records: records,
            shifts: shifts,
            payments: payments,
            spends: spends,
            incomes: incomes,
            today: today ?? self.today,
            baseCode: baseCode,
            convert: convert ?? toRubles
        )
    }
    
    private func steps(
        _ records: [BalanceRecord],
        shifts: [BalanceRecord] = [],
        payments: [Payment] = [],
        spends: [Spend] = [],
        incomes: [Spend] = [],
        convert: BalanceCalculator.Conversion? = nil
    ) -> [BalanceStep] {
        calculator.steps(records: records, shifts: shifts, payments: payments, spends: spends, incomes: incomes, baseCode: "RUB", convert: convert ?? toRubles)
    }
    
    // MARK: - Sum and base
    
    @Test func noRecordsGiveNoBalance() {
        let spends = [spend(1_200, "2026-11-12")]
        let payments = [payment(1_000, first: "2026-01-15")]
        let future = [spend(500, "2026-11-25")]
        
        #expect(summary([], payments: payments, spends: spends, incomes: [income(3_000, "2026-11-15")]) == nil)
        #expect(steps([], payments: payments, spends: spends).isEmpty)
        #expect(calculator.changes(records: [], spends: future, incomes: [], today: today, baseCode: "RUB", convert: toRubles).isEmpty)
    }
    
    @Test func startAloneIsTheBalance() {
        let start = record(50_000, "2026-11-10")
        
        #expect(summary([start]) == balance(Decimal(50_000)))
        #expect(summary([start], today: Fixture.day("2026-11-10")) == balance(Decimal(50_000)))
        #expect(summary([start], today: Fixture.moment("2026-11-10", 8)) == balance(Decimal(50_000)))
        #expect(summary([start])?.isApproximate == false)
    }
    
    @Test func latestRecordIsTheBaseWhateverTheOrderGiven() throws {
        let first = record(10_000, "2026-11-05")
        let second = record(20_000, "2026-11-10", 9)
        let third = record(30_000, "2026-11-10", 18)
        let between = spend(700, "2026-11-10", created: Fixture.moment("2026-11-10", 12))
        let after = spend(1_000, "2026-11-12")
        let lowerID = try #require(UUID(uuidString: "00000000-0000-0000-0000-000000000001"))
        let higherID = try #require(UUID(uuidString: "00000000-0000-0000-0000-000000000002"))
        let lower = record(1, "2026-11-15", 9, id: lowerID)
        let higher = record(2, "2026-11-15", 9, id: higherID)
        
        #expect(calculator.ordered([third, first, second]).map(\.id) == [first.id, second.id, third.id])
        #expect(summary([third, first, second], spends: [between, after]) == balance(Decimal(29_000)))
        #expect(summary([second, first, third], spends: [between, after]) == balance(Decimal(29_000)))
        #expect(summary([first, second], spends: [between, after]) == balance(Decimal(18_300)))
        #expect(summary([higher, lower]) == balance(Decimal(2)))
        #expect(summary([lower, higher]) == balance(Decimal(2)))
    }
    
    @Test func spendsLowerAndIncomesRaiseAfterTheBase() {
        let start = record(50_000, "2026-11-10")
        
        #expect(summary([start], spends: [spend(1_200, "2026-11-12")], incomes: [income(3_000, "2026-11-15")]) == balance(Decimal(51_800)))
    }
    
    @Test func movementTellsWhatWentOutAndCameInAfterTheBase() {
        let records = [record(40_000, "2026-11-01"), record(50_000, "2026-11-10")]
        let spends = [spend(700, "2026-11-05"), spend(1_200, "2026-11-12"), spend(100, "2026-11-25")]
        let marked = marked(payment(500, first: "2026-11-14"), 800, on: "2026-11-14", at: Fixture.moment("2026-11-14", 10))
        let movement = calculator.movement(
            records: records,
            payments: [marked],
            spends: spends,
            incomes: [income(3_000, "2026-11-15"), income(9_000, "2026-11-02")],
            today: today,
            baseCode: "RUB",
            convert: toRubles
        )
        
        #expect(movement == BalanceMovement(spent: 2_000, received: 3_000))
        #expect(calculator.movement(records: [], payments: [], spends: spends, incomes: [], today: today, baseCode: "RUB", convert: toRubles) == nil)
    }
    
    @Test func negativeStartGoesFurtherBelowZero() {
        let start = record(-2_000, "2026-11-10")
        
        #expect(summary([start], spends: [spend(500, "2026-11-12")]) == balance(Decimal(-2_500)))
        #expect(summary([start], spends: [spend(500, "2026-11-12")], incomes: [income(3_000, "2026-11-14")]) == balance(Decimal(500)))
    }
    
    // MARK: - Dates relative to the base
    
    @Test func recordsDatedBeforeTheBaseNeverMoveTheSum() {
        let start = record(50_000, "2026-11-10")
        let backDated = spend(700, "2026-11-08", created: Fixture.moment("2026-11-15", 10))
        let earlier = spend(300, "2026-11-09", created: Fixture.moment("2026-11-09", 20))
        let lateIncome = income(1_000, "2026-11-09", created: Fixture.moment("2026-11-12", 10))
        let rent = payment(1_000, first: "2026-01-05", kind: .expense)
        let power = marked(payment(nil, first: "2026-01-07", kind: .expense), 2_500, on: "2026-11-07", at: Fixture.moment("2026-11-15", 10))
        
        #expect(summary([start], payments: [rent, power], spends: [backDated, earlier], incomes: [lateIncome]) == balance(Decimal(50_000)))
    }
    
    @Test func sameDayRecordCreatedAfterTheBaseCounts() {
        let start = record(50_000, "2026-11-10", 9)
        let lunch = spend(400, "2026-11-10", created: Fixture.moment("2026-11-10", 13))
        let nextDay = spend(250, "2026-11-10", created: Fixture.moment("2026-11-11", 10))
        let refund = income(1_000, "2026-11-10", created: Fixture.moment("2026-11-10", 9).addingTimeInterval(1))
        
        #expect(summary([start], spends: [lunch, nextDay], incomes: [refund]) == balance(Decimal(50_350)))
    }
    
    @Test func sameDayRecordCreatedBeforeTheBaseIsInside() {
        let start = record(50_000, "2026-11-10", 9)
        let breakfast = spend(400, "2026-11-10", created: Fixture.moment("2026-11-10", 8))
        let sameMoment = spend(300, "2026-11-10", created: Fixture.moment("2026-11-10", 9))
        let cashback = income(1_000, "2026-11-10", created: Fixture.moment("2026-11-10", 7))
        
        #expect(summary([start], spends: [breakfast, sameMoment], incomes: [cashback]) == balance(Decimal(50_000)))
    }
    
    @Test func futureDatedRecordWaitsForItsDay() {
        let start = record(50_000, "2026-11-10")
        let planned = spend(1_000, "2026-11-25", created: Fixture.moment("2026-11-12", 10))
        let bonus = income(2_000, "2026-11-30", created: Fixture.moment("2026-11-12", 10))
        
        #expect(summary([start], spends: [planned], incomes: [bonus], today: today) == balance(Decimal(50_000)))
        #expect(summary([start], spends: [planned], incomes: [bonus], today: Fixture.day("2026-11-24")) == balance(Decimal(50_000)))
        #expect(summary([start], spends: [planned], incomes: [bonus], today: Fixture.day("2026-11-25")) == balance(Decimal(49_000)))
        #expect(summary([start], spends: [planned], incomes: [bonus], today: Fixture.day("2026-11-30")) == balance(Decimal(51_000)))
    }
    
    @Test func baseDatedAfterTodayKeepsItsAmount() {
        let start = record(50_000, "2026-11-25")
        let between = spend(500, "2026-11-22", created: Fixture.moment("2026-11-21", 10))
        let later = spend(300, "2026-11-26", created: Fixture.moment("2026-11-21", 10))
        let rent = payment(1_000, first: "2026-01-21", kind: .expense)
        
        #expect(summary([start], payments: [rent], spends: [between, later]) == balance(Decimal(50_000)))
        #expect(summary([start], payments: [rent], spends: [between, later], today: Fixture.day("2026-11-26")) == balance(Decimal(49_700)))
    }
    
    // MARK: - Payments
    
    @Test func markMadeAfterTheBaseOnItsDayIsSubtracted() {
        let start = record(50_000, "2026-11-10", 9)
        let byTheBill = marked(payment(nil, first: "2026-01-10", kind: .expense), 3_000, on: "2026-11-10", at: Fixture.moment("2026-11-10", 18))
        let fixed = marked(payment(1_000, first: "2026-01-10", kind: .expense), 1_100, on: "2026-11-10", at: Fixture.moment("2026-11-10", 18))
        
        #expect(summary([start], payments: [byTheBill]) == balance(Decimal(47_000)))
        #expect(summary([start], payments: [fixed]) == balance(Decimal(49_900)))
        #expect(summary([start], payments: [byTheBill, fixed]) == balance(Decimal(46_900)))
    }
    
    @Test func markMadeBeforeTheBaseOnItsDayIsInside() {
        let start = record(50_000, "2026-11-10", 9)
        let byTheBill = marked(payment(nil, first: "2026-01-10", kind: .expense), 3_000, on: "2026-11-10", at: Fixture.moment("2026-11-10", 8))
        let fixed = marked(payment(1_000, first: "2026-01-10", kind: .expense), 1_100, on: "2026-11-10", at: Fixture.moment("2026-11-10", 8))
        let unknownMoment = marked(payment(2_000, first: "2026-01-10", kind: .expense), 2_400, on: "2026-11-10", at: nil)
        
        #expect(summary([start], payments: [byTheBill, fixed, unknownMoment]) == balance(Decimal(50_000)))
    }
    
    @Test func paymentDueOnTheBaseDayIsInside() {
        let start = record(50_000, "2026-11-10", 9)
        let rent = payment(1_000, first: "2026-01-10", kind: .expense)
        
        #expect(summary([start], payments: [rent]) == balance(Decimal(50_000)))
        #expect(summary([start], payments: [rent], today: Fixture.day("2026-12-09")) == balance(Decimal(50_000)))
        #expect(summary([start], payments: [rent], today: Fixture.day("2026-12-10")) == balance(Decimal(49_000)))
    }
    
    @Test func paymentLeavesAtTheStartOfItsDueDayWithoutAMark() {
        let start = record(50_000, "2026-11-10", 9)
        let netflix = payment(1_000, first: "2026-01-15")
        let lessons = payment(100, first: "2026-11-03", cycle: .weekly)
        
        #expect(summary([start], payments: [netflix], today: Fixture.moment("2026-11-14", 23)) == balance(Decimal(50_000)))
        #expect(summary([start], payments: [netflix], today: Fixture.day("2026-11-15")) == balance(Decimal(49_000)))
        #expect(summary([start], payments: [netflix, lessons], today: Fixture.day("2026-11-16")) == balance(Decimal(49_000)))
        #expect(summary([start], payments: [netflix, lessons], today: Fixture.day("2026-11-17")) == balance(Decimal(48_900)))
    }
    
    @Test func paidMarkOnlyChangesThatDaysAmount() {
        let start = record(50_000, "2026-11-01", 9)
        let gym = marked(payment(1_000, first: "2026-01-05"), 1_500, on: "2026-11-05", at: Fixture.moment("2026-11-06", 10))
        let phone = marked(payment(2_000, first: "2026-01-07"), 2_000, on: "2026-11-07", at: Fixture.moment("2026-11-07", 10))
        let december = Fixture.day("2026-12-10")
        
        #expect(summary([start], payments: [gym]) == balance(Decimal(48_500)))
        #expect(summary([start], payments: [gym], today: december) == balance(Decimal(47_500)))
        #expect(summary([start], payments: [phone], today: december) == summary([start], payments: [payment(2_000, first: "2026-01-07")], today: december))
        #expect(summary([start], payments: [gym, phone], today: december) == balance(Decimal(43_500)))
    }
    
    @Test func paymentWithoutAFixedAmountSubtractsNothingUntilMarked() {
        let start = record(50_000, "2026-11-01", 9)
        let power = payment(nil, first: "2026-01-05", kind: .expense)
        let abroad = payment(nil, first: "2026-01-06", kind: .expense, code: "ZZZ")
        let december = Fixture.day("2026-12-10")
        
        #expect(summary([start], payments: [power, abroad], today: december) == balance(Decimal(50_000)))
        #expect(summary([start], payments: [marked(power, 2_000, on: "2026-11-05", at: Fixture.moment("2026-11-05", 20)), abroad], today: december) == balance(Decimal(48_000)))
    }
    
    @Test func pausedDatesAreSkipped() {
        let start = record(50_000, "2026-11-01", 9)
        var gym = payment(1_000, first: "2026-01-05")
        gym.pauses = [PausePeriod(start: Fixture.day("2026-11-01"), end: Fixture.day("2026-12-01"))]
        var magazine = payment(500, first: "2026-01-08")
        magazine.pauses = [PausePeriod(start: Fixture.day("2026-11-01"))]
        magazine.isArchived = true
        
        #expect(summary([start], payments: [gym, magazine], today: Fixture.day("2026-12-10")) == balance(Decimal(49_000)))
    }
    
    @Test func pausedOnItsDueDayKeepsThatDaysCharge() {
        let start = record(50_000, "2026-11-01", 9)
        let gym = marked(payment(1_000, first: "2026-01-05"), 1_200, on: "2026-11-05", at: Fixture.moment("2026-11-05", 10))
        var paused = gym
        paused.togglePause(today: Fixture.moment("2026-11-05", 15), from: Fixture.day("2026-11-06"))
        var resumed = paused
        resumed.togglePause(today: Fixture.moment("2026-11-05", 16))
        let december = Fixture.day("2026-12-10")
        
        #expect(summary([start], payments: [paused], today: Fixture.moment("2026-11-05", 15)) == balance(Decimal(48_800)))
        #expect(summary([start], payments: [paused], today: december) == balance(Decimal(48_800)))
        #expect(summary([start], payments: [resumed], today: december) == summary([start], payments: [gym], today: december))
        #expect(summary([start], payments: [resumed], today: december) == balance(Decimal(47_800)))
    }
    
    @Test func subscriptionBackDatedTo2019ChargesOnlyAfterTheBase() {
        let start = record(50_000, "2026-11-10", 9)
        let music = payment(500, first: "2019-03-15")
        
        #expect(summary([start], payments: [music], today: Fixture.day("2026-12-20")) == balance(Decimal(49_000)))
    }
    
    @Test func endedPaymentStopsAtItsLastDate() {
        let start = record(50_000, "2026-11-01", 9)
        let course = payment(1_000, first: "2026-01-05", last: "2026-11-05")
        
        #expect(summary([start], payments: [course], today: Fixture.day("2027-01-10")) == balance(Decimal(49_000)))
    }
    
    @Test func pastPriceAppliesToItsDates() {
        let start = record(50_000, "2026-11-01", 9)
        var internet = payment(1_200, first: "2026-01-05")
        internet.pastPrices = [PastPrice(amount: 1_000, end: Fixture.day("2026-12-01"))]
        var water = payment(800, first: "2026-01-06", kind: .expense)
        water.pastPrices = [PastPrice(amount: nil, end: Fixture.day("2026-12-01"))]
        let december = Fixture.day("2026-12-10")
        
        #expect(summary([start], payments: [internet], today: december) == balance(Decimal(47_800)))
        #expect(summary([start], payments: [internet, water], today: december) == balance(Decimal(47_000)))
    }
    
    // MARK: - Incomes
    
    @Test func lateMarkedSalaryCountsByItsPlanDay() {
        let start = record(50_000, "2026-11-07", 9)
        let late = receipt(planned: "2026-11-05", marked: "2026-11-08", at: 10)
        
        #expect(calculator.effectiveDay(of: late) == "2026-11-05")
        #expect(summary([start], incomes: [late]) == balance(Decimal(50_000)))
    }
    
    @Test func earlyMarkedSalaryIsNotCountedTwice() {
        let start = record(50_000, "2026-11-10", 9)
        let early = receipt(planned: "2026-11-25", marked: "2026-11-08", at: 10)
        
        #expect(calculator.effectiveDay(of: early) == "2026-11-08")
        #expect(summary([start], incomes: [early], today: Fixture.day("2026-11-26")) == balance(Decimal(50_000)))
    }
    
    @Test func earlyMarkedSalaryCountsFromItsMarkDay() {
        let start = record(50_000, "2026-11-05", 9)
        let early = receipt(planned: "2026-11-25", marked: "2026-11-08", at: 10)
        
        #expect(summary([start], incomes: [early], today: Fixture.day("2026-11-07")) == balance(Decimal(50_000)))
        #expect(summary([start], incomes: [early], today: Fixture.day("2026-11-09")) == balance(Decimal(140_000)))
        #expect(summary([start], incomes: [early], today: Fixture.day("2026-11-26")) == balance(Decimal(140_000)))
    }
    
    @Test func receiptOnTheBaseDayCreatedAfterTheBaseCounts() {
        let start = record(50_000, "2026-11-05", 9)
        let afternoon = receipt(planned: "2026-11-05", marked: "2026-11-05", at: 14)
        let morning = receipt(40_000, planned: "2026-11-05", marked: "2026-11-05", at: 8, plan: Fixture.plan("Аванс", amount: 40_000))
        let plain = Fixture.record(.income, 1_000, on: "2026-11-05")
        
        #expect(calculator.effectiveDay(of: plain) == "2026-11-05")
        #expect(summary([start], incomes: [afternoon, morning]) == balance(Decimal(140_000)))
    }
    
    // MARK: - Currency
    
    @Test func spendUsesItsSnapshotAndTheRestTodaysRate() {
        let start = record(50_000, "2026-11-01", 9)
        var snapshot = spend(10, "2026-11-03", code: "USD")
        snapshot.baseCode = "RUB"
        snapshot.baseAmount = 850
        let euros = spend(10, "2026-11-04", code: "EUR")
        let dollars = income(20, "2026-11-06", code: "USD")
        let cloud = payment(10, first: "2026-01-05", code: "USD")
        
        #expect(summary([start], payments: [cloud], spends: [snapshot, euros], incomes: [dollars]) == balance(Decimal(49_050)))
    }
    
    @Test func snapshotInAnotherMainCurrencyFallsBackToTheLiveRate() {
        let start = record(50_000, "2026-11-01", 9)
        var snapshot = spend(10, "2026-11-03", code: "USD")
        snapshot.baseCode = "EUR"
        snapshot.baseAmount = 9
        let toEuros: BalanceCalculator.Conversion = { Fixture.exchange($0, $1, "EUR") }
        
        #expect(summary([start], spends: [snapshot]) == balance(Decimal(49_100)))
        #expect(summary([start], spends: [snapshot], baseCode: "EUR", convert: toEuros) == balance(Decimal(491)))
    }
    
    @Test func recordInAnotherCurrencyConvertsAtTodaysRate() {
        let dollars = record(1_000, "2026-11-10", 9, code: "USD")
        let rubles = record(50_000, "2026-11-10", 9)
        let noRates: BalanceCalculator.Conversion = { _, _ in nil }
        
        #expect(summary([dollars], spends: [spend(1_000, "2026-11-12")]) == balance(Decimal(89_000)))
        #expect(summary([rubles], spends: [spend(1_000, "2026-11-12")], convert: noRates) == balance(Decimal(49_000)))
    }
    
    @Test func missingRateLeavesTheItemOutAndCountsItOnce() {
        let start = record(50_000, "2026-11-01", 9)
        let local = spend(100, "2026-11-03", code: "ZZZ")
        let coffee = spend(500, "2026-11-04")
        let foreign = marked(payment(100, first: "2026-01-05", code: "ZZZ"), 150, on: "2026-11-05", at: Fixture.moment("2026-11-05", 20))
        let result = summary([start], payments: [foreign], spends: [local, coffee], today: Fixture.day("2026-12-10"))
        
        #expect(result == balance(Decimal(49_500), excluded: 2))
        #expect(result?.isApproximate == true)
    }
    
    @Test func baseRecordWithoutARateGivesNoAmount() {
        let start = record(50_000, "2026-11-01", 9)
        let local = record(100, "2026-11-10", 9, code: "ZZZ")
        let coffee = spend(500, "2026-11-12")
        let market = spend(20, "2026-11-13", code: "ZZZ")
        
        #expect(summary([local], spends: [coffee]) == balance(nil, excluded: 1))
        #expect(summary([local], spends: [coffee, market]) == balance(nil, excluded: 2))
        #expect(steps([start, local], spends: [spend(1_000, "2026-11-05")]).last?.difference == nil)
        #expect(steps([local, record(48_000, "2026-11-15", 9)], spends: [coffee]).last?.difference == nil)
    }
    
    // MARK: - History
    
    @Test func startHasNoDifference() {
        let start = record(50_000, "2026-11-01", 9)
        let adjustment = record(48_000, "2026-11-10", 9)
        let local = record(100, "2026-11-01", 9, code: "ZZZ")
        let history = steps([adjustment, start], spends: [spend(1_000, "2026-11-05")])
        
        #expect(steps([start]) == [BalanceStep(record: start, isStart: true, difference: nil, excludedCount: 0)])
        #expect(history.map(\.record.id) == [start.id, adjustment.id])
        #expect(history.first == BalanceStep(record: start, isStart: true, difference: nil, excludedCount: 0))
        #expect(history.last?.isStart == false)
        #expect(steps([local], spends: [spend(1_000, "2026-11-05", code: "ZZZ")]) == [BalanceStep(record: local, isStart: true, difference: nil, excludedCount: 0)])
    }
    
    @Test func differenceIsTheEnteredSumMinusTheComputedOne() {
        let start = record(50_000, "2026-11-01", 9)
        let adjustment = record(48_500, "2026-11-10", 9)
        let spends = [spend(1_000, "2026-11-05")]
        
        #expect(steps([start, adjustment], spends: spends).map(\.difference) == [nil, Decimal(-500)])
        #expect(summary([start, adjustment], spends: spends) == balance(Decimal(48_500)))
    }
    
    @Test func laterBackDatedSpendShrinksTheDifferenceButNotTheSum() {
        let start = record(50_000, "2026-11-01", 9)
        let adjustment = record(48_500, "2026-11-10", 9)
        let spends = [spend(1_000, "2026-11-05"), spend(300, "2026-11-07", created: Fixture.moment("2026-11-12", 10))]
        
        #expect(steps([start, adjustment], spends: spends).map(\.difference) == [nil, Decimal(-200)])
        #expect(summary([start, adjustment], spends: spends) == balance(Decimal(48_500)))
    }
    
    @Test func deletingTheLatestRecordMakesThePreviousTheBase() {
        let start = record(50_000, "2026-11-01", 9)
        let adjustment = record(48_500, "2026-11-10", 9)
        let spends = [spend(1_000, "2026-11-05"), spend(200, "2026-11-12")]
        
        #expect(summary([start, adjustment], spends: spends) == balance(Decimal(48_300)))
        #expect(summary([start], spends: spends) == balance(Decimal(48_800)))
        #expect(steps([start], spends: spends) == [BalanceStep(record: start, isStart: true, difference: nil, excludedCount: 0)])
    }
    
    @Test func paymentDueOnAnAdjustmentDayBelongsToTheSegmentBeforeIt() {
        let start = record(50_000, "2026-11-01", 9)
        let adjustment = record(49_000, "2026-11-10", 9)
        let rent = payment(1_000, first: "2026-01-10", kind: .expense)
        let markedLater = marked(rent, 1_200, on: "2026-11-10", at: Fixture.moment("2026-11-10", 18))
        let markedEarlier = marked(rent, 1_200, on: "2026-11-10", at: Fixture.moment("2026-11-10", 8))
        
        #expect(steps([start, adjustment], payments: [rent]).last?.difference == Decimal(0))
        #expect(summary([start, adjustment], payments: [rent]) == balance(Decimal(49_000)))
        #expect(steps([start, adjustment], payments: [markedLater]).last?.difference == Decimal(0))
        #expect(summary([start, adjustment], payments: [markedLater]) == balance(Decimal(48_800)))
        #expect(steps([start, adjustment], payments: [markedEarlier]).last?.difference == Decimal(200))
        #expect(summary([start, adjustment], payments: [markedEarlier]) == balance(Decimal(49_000)))
    }
    
    @Test func stepsPartitionEveryFlowOnce() {
        let start = record(100_000, "2026-10-01", 9)
        let october = record(90_000, "2026-10-15", 12)
        let november = record(95_000, "2026-11-01", 9)
        let latest = record(80_000, "2026-11-10", 20)
        let records = [latest, start, november, october]
        let spends = [
            spend(2_000, "2026-10-05"),
            spend(500, "2026-10-15", created: Fixture.moment("2026-10-15", 8)),
            spend(700, "2026-10-15", created: Fixture.moment("2026-10-15", 13)),
            spend(1_000, "2026-10-20"),
            spend(300, "2026-10-01", created: Fixture.moment("2026-10-01", 8)),
            spend(400, "2026-10-03", created: Fixture.moment("2026-11-05", 10)),
            spend(600, "2026-11-10", created: Fixture.moment("2026-11-10", 21)),
            spend(250, "2026-11-05"),
            spend(10, "2026-10-25", code: "ZZZ")
        ]
        let incomes = [
            income(20_000, "2026-10-25"),
            receipt(10_000, planned: "2026-11-05", marked: "2026-11-03", at: 10)
        ]
        let insurance = payment(3_000, first: "2026-01-15", kind: .expense)
        var rent = payment(1_500, first: "2026-01-10", kind: .expense)
        rent = marked(rent, 1_600, on: "2026-10-10", at: Fixture.moment("2026-10-12", 10))
        rent = marked(rent, 1_800, on: "2026-11-10", at: Fixture.moment("2026-11-10", 21))
        let foreign = payment(50, first: "2026-01-20", code: "ZZZ")
        let payments = [insurance, rent, foreign]
        let history = steps(records, payments: payments, spends: spends, incomes: incomes)
        let differences = history.compactMap(\.difference).reduce(Decimal(0)) { $0 + $1 }
        let segments = Decimal(-7_500) + Decimal(18_300) + Decimal(8_250)
        
        #expect(history.map(\.record.id) == [start.id, october.id, november.id, latest.id])
        #expect(history.map(\.difference) == [nil, Decimal(-2_500), Decimal(-13_300), Decimal(-23_250)])
        #expect(history.map(\.excludedCount) == [0, 0, 2, 0])
        #expect(differences == Decimal(-39_050))
        #expect(latest.amount == start.amount + segments + differences)
        #expect(summary([start], payments: payments, spends: spends, incomes: incomes, today: Fixture.day("2026-10-15")) == balance(Decimal(91_800)))
        #expect(summary([start, october], payments: payments, spends: spends, incomes: incomes, today: Fixture.day("2026-11-01")) == balance(Decimal(108_300), excluded: 2))
        #expect(summary([start, october, november], payments: payments, spends: spends, incomes: incomes, today: Fixture.day("2026-11-10")) == balance(Decimal(102_350)))
        #expect(summary(records, payments: payments, spends: spends, incomes: incomes) == balance(Decimal(76_100), excluded: 1))
    }
    
    // MARK: - Shifts
    
    @Test func shiftAfterTheBaseMovesTheSumAndOneBeforeItDoesNot() {
        let start = record(50_000, "2026-11-01")
        let adjustment = record(48_000, "2026-11-10")
        let afterAdjustment = shift(-799, after: adjustment)
        let afterStart = shift(-799, after: start)
        
        #expect(summary([start, adjustment], shifts: [afterAdjustment]) == balance(Decimal(47_201)))
        #expect(steps([start, adjustment], shifts: [afterAdjustment]).map { $0.difference } == [nil, Decimal(-2_000)])
        #expect(summary([start, adjustment], shifts: [afterStart]) == balance(Decimal(48_000)))
        #expect(steps([start, adjustment], shifts: [afterStart]).map { $0.difference } == [nil, Decimal(-1_201)])
        #expect(summary([], shifts: [afterStart]) == nil)
    }
    
    @Test func shiftAtOrBeforeTheStartIsIgnored() {
        let start = record(50_000, "2026-11-01")
        let adjustment = record(48_000, "2026-11-10")
        let early = BalanceRecord(amount: -5_000, currencyCode: "RUB", now: Fixture.moment("2026-10-30", 9), calendar: Fixture.calendar)
        let same = BalanceRecord(amount: -5_000, currencyCode: "RUB", day: start.day, createdAt: start.createdAt)
        
        #expect(summary([start], shifts: [early, same]) == summary([start]))
        #expect(summary([start, adjustment], shifts: [early, same]) == summary([start, adjustment]))
        #expect(steps([start, adjustment], shifts: [early, same]) == steps([start, adjustment]))
    }
    
    @Test func shiftInAnotherCurrencyConvertsAtTodaysRateOrIsLeftOut() {
        let start = record(50_000, "2026-11-01")
        let adjustment = record(48_000, "2026-11-10")
        let dollars = shift(-10, after: start, code: "USD")
        let unknown = shift(-5, after: start, code: "ZZZ")
        let history = steps([start, adjustment], shifts: [unknown])
        
        #expect(summary([start], shifts: [dollars]) == balance(Decimal(49_100)))
        #expect(summary([start], shifts: [unknown]) == balance(Decimal(50_000), excluded: 1))
        #expect(history.last?.excludedCount == 1)
        #expect(history.last?.difference == Decimal(-2_000))
    }
    
    @Test func paymentShiftsKeepTheSumAndEveryDifference() {
        let (start, october, november, spends, rent) = rentHistory()
        let records = [start, october, november]
        let kept = shifts(deleting: rent, records: [november, start, october], now: Fixture.moment("2026-12-10", 12))
        let december = Fixture.day("2026-12-10")
        let differences: [Decimal?] = [nil, -500, 1_000]
        
        #expect(kept.map { $0.record.amount } == [Decimal(-30_000), Decimal(-31_000), Decimal(-30_000)])
        #expect(kept.map { $0.record.id } == records.map { UUID.shift(of: rent.id, after: $0.id) })
        #expect(kept.map { $0.record.day } == records.map { $0.day })
        #expect(kept.map { $0.record.createdAt } == records.map { $0.createdAt.addingTimeInterval(1) })
        #expect(kept.allSatisfy { $0.record.currencyCode == "RUB" && $0.item == rent.id })
        #expect(summary(records, shifts: kept.map { $0.record }, spends: spends, today: december) == balance(Decimal(9_000)))
        #expect(summary(records, payments: [rent], spends: spends, today: december) == balance(Decimal(9_000)))
        #expect(steps(records, shifts: kept.map { $0.record }, spends: spends).map { $0.difference } == differences)
        #expect(steps(records, payments: [rent], spends: spends).map { $0.difference } == differences)
    }
    
    @Test func deletingRecordsLaterKeepsThePaymentsCharges() {
        let (start, october, november, spends, rent) = rentHistory()
        let kept = shifts(deleting: rent, records: [start, october, november], now: Fixture.moment("2026-12-10", 12)).map { $0.record }
        let december = Fixture.day("2026-12-10")
        let cases: [(records: [BalanceRecord], sum: Decimal, differences: [Decimal?])] = [
            ([start, november], 9_000, [nil, 500]),
            ([start, october], 8_000, [nil, -500]),
            ([october, november], 9_000, [nil, 1_000])
        ]
        
        for item in cases {
            #expect(summary(item.records, shifts: kept, spends: spends, today: december) == summary(item.records, payments: [rent], spends: spends, today: december))
            #expect(summary(item.records, shifts: kept, spends: spends, today: december) == balance(item.sum))
            #expect(steps(item.records, shifts: kept, spends: spends).map { $0.difference } == steps(item.records, payments: [rent], spends: spends).map { $0.difference })
            #expect(steps(item.records, shifts: kept, spends: spends).map { $0.difference } == item.differences)
        }
    }
    
    @Test func unlockedPaymentCountsFromTheDeletionOn() {
        let netflix = payment(1_000, first: "2026-01-05")
        let spotify = payment(2_000, first: "2026-01-10")
        let icloud = payment(4_000, first: "2026-01-15")
        let start = record(50_000, "2026-11-01")
        let adjustment = record(47_000, "2026-11-18")
        
        for records in [[start], [start, adjustment]] {
            let kept = shifts(deleting: netflix, records: records, added: [icloud], now: Fixture.moment("2026-11-20", 12))
            let after = kept.map { $0.record }
            
            #expect(kept == [BalanceShift(item: netflix.id, record: shift(3_000, after: start, item: netflix.id))])
            #expect(summary(records, shifts: after, payments: [spotify, icloud]) == summary(records, payments: [netflix, spotify]))
            #expect(summary(records, payments: [netflix, spotify]) == balance(Decimal(47_000)))
            #expect(steps(records, shifts: after, payments: [spotify, icloud]).map { $0.difference } == steps(records, payments: [netflix, spotify]).map { $0.difference })
        }
    }
    
    @Test func keptPlanDayKeepsAReceiptWhereItCounted() {
        let linked = receipt(planned: "2026-11-05", marked: "2026-11-08", at: 10)
        var kept = linked
        kept.planID = nil
        kept.planDay = nil
        kept.planAmount = nil
        kept.keptPlanDay = "2026-11-05"
        var bare = kept
        bare.keptPlanDay = nil
        var early = bare
        early.keptPlanDay = "2026-11-25"
        let records = [record(50_000, "2026-11-01"), record(52_000, "2026-11-06"), record(142_000, "2026-11-10")]
        let differences: [Decimal?] = [nil, -88_000, 90_000]
        
        #expect(calculator.effectiveDay(of: kept) == "2026-11-05")
        #expect(calculator.effectiveDay(of: bare) == "2026-11-08")
        #expect(calculator.effectiveDay(of: early) == "2026-11-08")
        #expect(steps(records, incomes: [kept]).map { $0.difference } == differences)
        #expect(steps(records, incomes: [linked]).map { $0.difference } == differences)
        #expect(steps(records, incomes: [bare]).map { $0.difference } == [nil, Decimal(2_000), Decimal(0)])
        #expect(summary(records, incomes: [kept]) == balance(Decimal(142_000)))
    }
    
    @Test func noRecordsOrOnlyEarlierChargesGiveNoShift() {
        let now = Fixture.moment("2026-11-20", 12)
        let ended = payment(1_000, first: "2026-01-15", last: "2026-10-15")
        
        #expect(shifts(deleting: payment(1_000, first: "2026-01-15"), records: [], now: now).isEmpty)
        #expect(shifts(deleting: ended, records: [record(50_000, "2026-11-01")], now: now).isEmpty)
    }
    
    @Test func missingRateLeavesNoShiftAndTheSumStays() {
        let start = record(50_000, "2026-11-01")
        let foreign = payment(50, first: "2026-01-15", code: "ZZZ")
        
        #expect(shifts(deleting: foreign, records: [start], now: Fixture.moment("2026-11-20", 12)).isEmpty)
        #expect(summary([start], payments: [foreign]) == balance(Decimal(50_000), excluded: 1))
        #expect(summary([start]) == balance(Decimal(50_000)))
    }
    
    @Test func shiftsKeepTheExactAmount() throws {
        let fraction = try #require(Decimal(string: "33.333"))
        let odd = payment(fraction, first: "2026-01-15")
        let kept = shifts(deleting: odd, records: [record(50_000, "2026-11-01")], now: Fixture.moment("2026-11-20", 12))
        
        #expect(kept.map { $0.record.amount } == [-fraction])
    }
    
    @Test func latestRecordAfterTodayGetsNoOpenShift() {
        let start = record(50_000, "2026-11-10")
        let ahead = record(49_000, "2026-11-25")
        let now = Fixture.moment("2026-11-20", 12)
        let due = payment(1_000, first: "2026-01-22")
        let kept = shifts(deleting: due, records: [start, ahead], now: now)
        
        #expect(kept == [BalanceShift(item: due.id, record: shift(-1_000, after: start, item: due.id))])
        #expect(summary([start, ahead], shifts: kept.map { $0.record }, today: now) == summary([start, ahead], payments: [due], today: now))
        #expect(summary([start, ahead], payments: [due], today: now) == balance(Decimal(49_000)))
        #expect(steps([start, ahead], shifts: kept.map { $0.record }).map { $0.difference } == [nil, Decimal(0)])
        #expect(steps([start, ahead], payments: [due]).map { $0.difference } == [nil, Decimal(0)])
    }
    
    @Test func openShiftSitsRightAfterALatestRecordAheadOfTheClock() {
        let start = record(50_000, "2026-11-20", 18)
        let now = Fixture.moment("2026-11-20", 12)
        let bill = marked(payment(1_000, first: "2026-01-20", kind: .expense), 1_100, on: "2026-11-20", at: Fixture.moment("2026-11-20", 19))
        let kept = shifts(deleting: bill, records: [start], now: now)
        
        #expect(kept == [BalanceShift(item: bill.id, record: shift(-100, after: start, item: bill.id))])
        #expect(summary([start], shifts: kept.map { $0.record }, today: now) == summary([start], payments: [bill], today: now))
        #expect(summary([start], payments: [bill], today: now) == balance(Decimal(49_900)))
    }
    
    @Test func shiftIDsAreStablePerItemAndSegment() {
        let item = UUID()
        let anchor = UUID()
        let (start, october, november, _, rent) = rentHistory()
        let records = [november, start, october]
        let now = Fixture.moment("2026-12-10", 12)
        
        #expect(UUID.shift(of: item, after: anchor) == UUID.shift(of: item, after: anchor))
        #expect(UUID.shift(of: item, after: anchor) != UUID.shift(of: UUID(), after: anchor))
        #expect(UUID.shift(of: item, after: anchor) != UUID.shift(of: item, after: UUID()))
        #expect(shifts(deleting: rent, records: records, now: now) == shifts(deleting: rent, records: records, now: now))
    }
    
    // MARK: - Imported records
    
    @Test func importedSpendsAndIncomesNeverCountWhateverTheirDate() {
        let start = record(50_000, "2026-11-01")
        var early = spend(300, "2026-11-05")
        early.importDay = "2026-11-10"
        var late = spend(500, "2026-11-15")
        late.importDay = "2026-11-10"
        var refund = income(1_000, "2026-11-07")
        refund.importDay = "2026-11-10"
        var foreign = spend(10, "2026-11-08", code: "ZZZ")
        foreign.importDay = "2026-11-10"
        var future = spend(700, "2026-11-25")
        future.importDay = "2026-11-10"
        let changes = calculator.changes(records: [start], spends: [future, spend(400, "2026-11-26")], incomes: [], today: today, baseCode: "RUB", convert: toRubles)
        
        #expect(summary([start], spends: [early, late, foreign, spend(200, "2026-11-06")], incomes: [refund]) == balance(Decimal(49_800)))
        #expect(changes.map { $0.day } == ["2026-11-26"])
    }
    
    @Test func importedPaymentChargesOnlyAfterItsImportDayMarksIncluded() {
        let start = record(50_000, "2026-11-01")
        var netflix = marked(payment(799, first: "2026-10-05"), 999, on: "2026-11-05", at: Fixture.moment("2026-11-06", 10))
        netflix.importDay = "2026-11-05"
        
        #expect(summary([start], payments: [netflix]) == balance(Decimal(50_000)))
        #expect(summary([start], payments: [netflix], today: Fixture.day("2026-12-05")) == balance(Decimal(49_201)))
        #expect(steps([start, record(50_000, "2026-11-10")], payments: [netflix]).map { $0.difference } == [nil, Decimal(0)])
    }
    
    // MARK: - Shifts of one-off records
    
    @Test func spendAndIncomeShiftsKeepTheSumAndEveryDifference() {
        let start = record(100_000, "2026-10-01")
        let october = record(99_000, "2026-10-20")
        let coffee = spend(500, "2026-10-10")
        let bonus = income(2_000, "2026-10-25")
        let now = Fixture.moment("2026-11-20", 12)
        let keptCoffee = calculator.shifts(of: coffee.id, records: [start, october], removed: BalanceItems(spends: [coffee]), now: now, baseCode: "RUB", convert: toRubles)
        let keptBonus = calculator.shifts(of: bonus.id, records: [start, october], removed: BalanceItems(incomes: [bonus]), now: now, baseCode: "RUB", convert: toRubles)
        let kept = (keptCoffee + keptBonus).map { $0.record }
        
        #expect(keptCoffee.map { $0.record.amount } == [Decimal(-500)])
        #expect(keptCoffee.map { $0.record.id } == [UUID.shift(of: coffee.id, after: start.id)])
        #expect(keptBonus.map { $0.record.amount } == [Decimal(2_000)])
        #expect(keptBonus.map { $0.record.id } == [UUID.shift(of: bonus.id, after: october.id)])
        #expect(summary([start, october], shifts: kept) == summary([start, october], spends: [coffee], incomes: [bonus]))
        #expect(summary([start, october], shifts: kept) == balance(Decimal(101_000)))
        #expect(steps([start, october], shifts: kept).map { $0.difference } == [nil, Decimal(-500)])
    }
    
    // MARK: - Widget, invariant, speed
    
    @Test func widgetChangesHoldOnlyFutureDatedSpendsAndIncomes() {
        let start = record(50_000, "2026-11-10", 9)
        let spends = [
            spend(100, "2026-11-15"),
            spend(300, "2026-11-22"),
            spend(200, "2026-11-22"),
            spend(10, "2026-11-25", code: "ZZZ"),
            spend(50, "2026-11-09"),
            spend(400, "2026-11-21", created: Fixture.moment("2026-11-08", 10))
        ]
        let incomes = [
            income(1_000, "2026-11-25"),
            receipt(planned: "2026-11-28", marked: "2026-11-12", at: 10)
        ]
        let expected = [
            WidgetBalance.Change(day: "2026-11-21", amount: -400, excludedCount: 0),
            WidgetBalance.Change(day: "2026-11-22", amount: -500, excludedCount: 0),
            WidgetBalance.Change(day: "2026-11-25", amount: 1_000, excludedCount: 1)
        ]
        let ahead = record(50_000, "2026-11-25", 9)
        let afterAhead = [spend(70, "2026-11-23"), spend(80, "2026-11-27")]
        
        #expect(calculator.changes(records: [start], spends: spends, incomes: incomes, today: today, baseCode: "RUB", convert: toRubles) == expected)
        #expect(calculator.changes(records: [ahead], spends: afterAhead, incomes: [], today: today, baseCode: "RUB", convert: toRubles) == [WidgetBalance.Change(day: "2026-11-27", amount: -80, excludedCount: 0)])
    }
    
    @Test func rightAfterSavingTheBalanceEqualsTheTypedSum() throws {
        let start = record(50_000, "2026-11-01", 9)
        let now = Fixture.moment("2026-11-20", 15)
        let spends = [
            spend(1_500, "2026-11-05"),
            spend(700, "2026-11-20", created: Fixture.moment("2026-11-20", 8)),
            spend(20, "2026-11-18", code: "USD"),
            spend(5, "2026-11-12", code: "ZZZ"),
            spend(3_000, "2026-11-25", created: Fixture.moment("2026-11-14", 10))
        ]
        let incomes = [income(12_000, "2026-11-17"), receipt(planned: "2026-11-05", marked: "2026-11-06", at: 10)]
        let rent = marked(payment(30_000, first: "2026-01-20", kind: .expense), 31_000, on: "2026-11-20", at: Fixture.moment("2026-11-20", 7))
        let power = marked(payment(nil, first: "2026-01-20", kind: .expense), 2_400, on: "2026-11-20", at: Fixture.moment("2026-11-20", 14))
        let phone = payment(600, first: "2026-01-16")
        let payments = [rent, power, phone]
        let before = try #require(summary([start], payments: payments, spends: spends, incomes: incomes, today: now))
        let computed = try #require(before.amount)
        let negative = try #require(Decimal(string: "-3250.75"))
        let typedSums = [computed, Decimal(0), negative, Decimal(1_000_000)]
        
        #expect(before == balance(Decimal(114_000), excluded: 1))
        
        for typed in typedSums {
            let saved = BalanceRecord(amount: typed, currencyCode: "RUB", now: now, calendar: Fixture.calendar)
            let records = [start, saved]
            
            #expect(summary(records, payments: payments, spends: spends, incomes: incomes, today: now) == balance(typed))
            #expect(summary(records, payments: payments, spends: spends, incomes: incomes, today: Fixture.moment("2026-11-20", 23)) == balance(typed))
            #expect(steps(records, payments: payments, spends: spends, incomes: incomes).last?.difference == typed - computed)
        }
        
        let dollars = BalanceRecord(amount: 100, currencyCode: "USD", now: now, calendar: Fixture.calendar)
        
        #expect(summary([start, dollars], payments: payments, spends: spends, incomes: incomes, today: now) == balance(Decimal(9_000)))
    }
    
    @Test func fiveYearsOfDataGiveTheExactSum() {
        let start = Fixture.day("2021-12-01")
        let today = Fixture.day("2026-11-27")
        let cycles: [BillingCycle] = [.monthly, .weekly, .quarterly, .yearly, .biweekly]
        let payments = (0..<100).map { index in
            var payment = payment(
                Decimal(100 + index),
                first: "2021-12-01",
                kind: index.isMultiple(of: 2) ? .subscription : .expense,
                code: index.isMultiple(of: 10) ? "USD" : "RUB",
                cycle: cycles[index % cycles.count]
            )
            payment.firstBillDate = Fixture.calendar.date(byAdding: .day, value: index * 3, to: start)!
            if index.isMultiple(of: 7) {
                payment.setPaidAmount(1, on: payment.firstBillDate)
            }
            return payment
        }
        let records = (0..<3_000).map { index in
            let moment = Fixture.calendar.date(byAdding: .hour, value: index * 14, to: start)!
            var record = Fixture.record(
                index.isMultiple(of: 4) ? .income : .spending,
                Decimal(index % 500 + 1),
                on: Fixture.calendar.dayString(from: moment),
                code: index.isMultiple(of: 50) ? "USD" : "RUB"
            )
            record.createdAt = moment
            return record
        }
        let spends = records.filter { $0.kind == .spending }
        let incomes = records.filter { $0.kind == .income }
        let base = record(1_000_000, "2021-11-30", 20)
        let result = calculator.summary(records: [base], payments: payments, spends: spends, incomes: incomes, today: today, baseCode: "RUB", convert: toRubles)
        let history = calculator.steps(records: [base], payments: payments, spends: spends, incomes: incomes, baseCode: "RUB", convert: toRubles)
        let window = DateInterval(start: Fixture.day("2021-11-30"), end: Fixture.day("2026-11-28"))
        let charged = TotalsCalculator(calendar: Fixture.calendar).billed(of: payments, in: window, convert: toRubles)
        let received = incomes.reduce(Decimal(0)) { $0 + (toRubles($1.amount, $1.currencyCode) ?? 0) }
        let spent = spends.reduce(Decimal(0)) { $0 + (toRubles($1.amount, $1.currencyCode) ?? 0) }
        let expected = Decimal(1_000_000) + received - spent - charged.amount
        
        #expect(charged.excludedCount == 0)
        #expect(result == balance(expected))
        #expect(history.count == 1)
    }
}
