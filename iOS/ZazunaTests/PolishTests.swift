//
//  PolishTests.swift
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
        #expect(summary.unpricedCount == 0)
    }
    
    @Test func perYearAndPerDayUseTheSameYearlyAmount() {
        let salary = Fixture.plan(amount: 90_000, cycle: .monthly)
        
        #expect(totals.summary(of: [salary], period: .year, today: today, convert: rublesOnly).amount == 1_080_000)
        #expect(totals.summary(of: [salary], period: .day, today: today, convert: rublesOnly).amount == Decimal(1_080_000) / 365)
    }
    
    @Test func unknownAmountsAndMissingRatesAreCountedApart() {
        let varies = Fixture.plan("Чаевые", amount: nil)
        let dollars = Fixture.plan("Фриланс", amount: 100, code: "USD")
        let summary = totals.summary(of: [varies, dollars], period: .month, today: today, convert: rublesOnly)
        
        #expect(summary.amount == 0)
        #expect(summary.unpricedCount == 1)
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
            defaults: UserDefaults(suiteName: UUID().uuidString)!,
            cacheURL: FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        )
        currency.baseCode = "RUB"
        let salary = Fixture.plan(first: "2026-09-05")
        try plans.save(salary)
        try incomes.save(Fixture.record(.income, 90_000, on: "2026-11-05", plan: salary, planDay: "2026-11-05", planAmount: 90_000))
        try incomes.save(Fixture.record(.income, 90_000, on: "2026-10-05", plan: salary, planDay: "2026-10-05", planAmount: 90_000))
        try incomes.save(Fixture.record(.income, 5_000, on: "2026-11-12", note: "Кэшбэк"))
        try spending.save(Fixture.record(.spending, 700, on: "2026-11-13"))
        
        let today = Fixture.day("2026-11-28")
        let totals = MonthTotals(paymentStore: PaymentStore(stack: stack), spendStore: spending, currency: currency)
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
    
    @Test func searchSkipsReceiptsOfRecurringIncomeBeforeItsLimit() throws {
        let incomes = SpendStore(stack: stack, kind: .income)
        let plans = IncomePlanStore(stack: stack, incomes: incomes)
        let salary = Fixture.plan(first: "2026-01-05")
        try plans.save(salary)
        
        for _ in 0..<201 {
            try incomes.save(Fixture.record(.income, 90_000, on: "2026-11-05", note: "Зарплата", plan: salary, planDay: "2026-11-05"))
        }
        
        try incomes.save(Fixture.record(.income, 3_000, on: "2026-10-01", note: "Зарплата у друга"))
        
        #expect(incomes.search("зарп", categoryIDs: []).map(\.note) == ["Зарплата у друга"])
    }
}

struct TrendsWindowTests {
    private let calculator = CashflowCalculator(calendar: Fixture.calendar)
    private let current = CashflowCalculator(calendar: Fixture.calendar).number(of: Fixture.day("2026-11-27"))
    private let custom = MonthSpan(first: 0, last: 0)
    
    private func months(_ span: MonthSpan) -> [Date] {
        span.numbers.map(calculator.start(ofMonth:))
    }
    
    @Test func presetsEndWithTheCurrentMonth() {
        #expect(months(calculator.span(of: .quarter, custom: custom, page: 0, current: current)) == Fixture.days("2026-09-01", "2026-10-01", "2026-11-01"))
        #expect(calculator.span(of: .halfYear, custom: custom, page: 0, current: current).count == 6)
        #expect(months(calculator.span(of: .year, custom: custom, page: 0, current: current)).first == Fixture.day("2025-12-01"))
    }
    
    @Test func pagingMovesTheWholeWindowBack() {
        let first = calculator.span(of: .quarter, custom: custom, page: 1, current: current)
        let second = calculator.span(of: .quarter, custom: custom, page: 2, current: current)
        
        #expect(months(first) == Fixture.days("2026-06-01", "2026-07-01", "2026-08-01"))
        #expect(second.last == first.first - 1)
    }
    
    @Test func customWindowKeepsItsLengthWhilePaging() {
        let chosen = MonthSpan(first: current - 13, last: current - 10)
        
        #expect(calculator.span(of: .custom, custom: chosen, page: 0, current: current) == chosen)
        #expect(calculator.span(of: .custom, custom: chosen, page: 1, current: current) == chosen.shifted(by: -4))
    }
    
    @Test func freeVersionOpensTheCurrentMonthAndFiveBefore() {
        let year = calculator.span(of: .year, custom: custom, page: 0, current: current)
        let half = calculator.span(of: .halfYear, custom: custom, page: 0, current: current)
        let locked = calculator.lockedSpan(of: year, current: current, isPremium: false)
        
        #expect(calculator.freeSpan(current: current).count == PremiumRules.freeTrendMonths)
        #expect(locked.map(months) == Fixture.days("2025-12-01", "2026-01-01", "2026-02-01", "2026-03-01", "2026-04-01", "2026-05-01"))
        #expect(calculator.lockedSpan(of: half, current: current, isPremium: false) == nil)
        #expect(calculator.lockedSpan(of: year, current: current, isPremium: true) == nil)
        #expect(calculator.lockedSpan(of: half.shifted(by: -6), current: current, isPremium: false) == half.shifted(by: -6))
    }
    
    @Test func monthsOutsideTheHistoryAreEmpty() {
        var october = FlowMonth(start: Fixture.day("2026-10-01"))
        october.outgoing = CostSummary(amount: 300)
        let shown = calculator.months(in: MonthSpan(first: current - 2, last: current), of: [october])
        
        #expect(shown.map(\.start) == Fixture.days("2026-09-01", "2026-10-01", "2026-11-01"))
        #expect(shown.map(\.outgoing.amount) == [0, 300, 0])
    }
    
    @Test func presetsCoverThisYearAndTheLastOne() {
        #expect(months(TrendsPreset.yearToDate.span(current: current)).first == Fixture.day("2026-01-01"))
        #expect(TrendsPreset.yearToDate.span(current: current).last == current)
        #expect(months(TrendsPreset.lastYear.span(current: current)) == (1...12).map { Fixture.day(String(format: "2025-%02d-01", $0)) })
    }
    
    @Test(arguments: ["Pacific/Kiritimati", "Pacific/Pago_Pago", "Asia/Kathmandu", "Europe/Moscow", "America/Santiago", "Australia/Lord_Howe"])
    func monthNumbersRoundTripInEveryTimeZone(zone: String) throws {
        var calendar = Calendar.zazuna
        calendar.timeZone = try #require(TimeZone(identifier: zone))
        let calculator = CashflowCalculator(calendar: calendar)
        
        for number in (2025 * 12)...(2027 * 12 + 2) {
            let start = calculator.start(ofMonth: number)
            let next = calculator.start(ofMonth: number + 1)
            
            #expect(calculator.number(of: start) == number, "\(zone) \(number)")
            #expect(calculator.number(of: next.addingTimeInterval(-1)) == number, "\(zone) last second of \(number)")
            #expect(calendar.component(.day, from: start) == 1)
        }
    }
    
    @Test(arguments: [CashflowRange.quarter, .halfYear, .year])
    func everyPresetEndsWithTheCurrentMonthAndPagesByItsLength(range: CashflowRange) throws {
        let length = try #require(range.months)
        
        for page in 0..<5 {
            let span = calculator.span(of: range, custom: custom, page: page, current: current)
            
            #expect(span.count == length)
            #expect(span.last == current - page * length)
            #expect(span.numbers.count == length)
        }
    }
    
    @Test func oneMonthCustomWindowPagesMonthByMonth() {
        let one = MonthSpan(first: current, last: current)
        
        #expect(calculator.span(of: .custom, custom: one, page: 1, current: current) == MonthSpan(first: current - 1, last: current - 1))
        #expect(calculator.span(of: .custom, custom: one, page: 7, current: current) == MonthSpan(first: current - 7, last: current - 7))
    }
    
    @Test func sixthMonthBackIsTheFirstLockedOne() {
        let seven = MonthSpan(first: current - 6, last: current)
        let six = MonthSpan(first: current - 5, last: current)
        let longest = MonthSpan(first: current - 23, last: current)
        let past = MonthSpan(first: current - 30, last: current - 20)
        
        #expect(calculator.lockedSpan(of: seven, current: current, isPremium: false) == MonthSpan(first: current - 6, last: current - 6))
        #expect(calculator.lockedSpan(of: six, current: current, isPremium: false) == nil)
        #expect(calculator.lockedSpan(of: longest, current: current, isPremium: false)?.count == 18)
        #expect(calculator.lockedSpan(of: past, current: current, isPremium: false) == past)
        #expect(calculator.lockedSpan(of: longest, current: current, isPremium: true) == nil)
    }
    
    @Test func presetsInJanuaryAreOneMonthAndTheWholeLastYear() {
        let january = calculator.number(of: Fixture.day("2027-01-03"))
        
        #expect(TrendsPreset.yearToDate.span(current: january) == MonthSpan(first: january, last: january))
        #expect(TrendsPreset.lastYear.span(current: january) == MonthSpan(first: january - 12, last: january - 1))
        #expect(calculator.start(ofMonth: TrendsPreset.lastYear.span(current: january).first) == Fixture.day("2026-01-01"))
        #expect(TrendsPreset.lastYear.span(current: january).count == 12)
    }
    
    @Test func customWindowPagesForwardButNeverPastTheCurrentMonth() {
        let lastYear = TrendsPreset.lastYear.span(current: current)
        let early = MonthSpan(first: current - 30, last: current - 28)
        
        #expect(calculator.span(of: .custom, custom: lastYear, page: -1, current: current) == MonthSpan(first: current - 11, last: current))
        #expect(calculator.span(of: .custom, custom: early, page: -2, current: current) == early.shifted(by: 6))
        #expect(calculator.span(of: .custom, custom: early, page: -20, current: current) == MonthSpan(first: current - 2, last: current))
        #expect(calculator.span(of: .year, custom: custom, page: 0, current: current).last == current)
    }
    
    @Test func earlierWindowIsPaywalledOnlyWhenAllOfItIsLocked() {
        let partly = MonthSpan(first: current - 7, last: current - 4)
        let wholly = MonthSpan(first: current - 9, last: current - 6)
        
        #expect(!calculator.isLocked(partly, current: current, isPremium: false))
        #expect(calculator.isLocked(wholly, current: current, isPremium: false))
        #expect(!calculator.isLocked(wholly, current: current, isPremium: true))
        #expect(!calculator.isLocked(MonthSpan(first: current - 5, last: current), current: current, isPremium: false))
    }
    
    @Test(arguments: zip(["Europe/Moscow", "America/New_York", "Asia/Tokyo"], ["America/New_York", "Europe/Moscow", "Pacific/Honolulu"]))
    func historyFromAnotherTimeZoneKeepsEveryMonth(home: String, away: String) throws {
        var built = Calendar.zazuna
        built.timeZone = try #require(TimeZone(identifier: home))
        var shown = Calendar.zazuna
        shown.timeZone = try #require(TimeZone(identifier: away))
        let spends = [
            Spend(amount: 300, currencyCode: "RUB", day: try #require(built.date(fromDay: "2026-10-15"))),
            Spend(amount: 200, currencyCode: "RUB", day: try #require(built.date(fromDay: "2026-11-01")))
        ]
        let history = CashflowCalculator(calendar: built).months(
            payments: [],
            spends: spends,
            incomes: [],
            categories: [],
            today: try #require(built.date(fromDay: "2026-11-27")),
            baseCode: "RUB",
            convert: Fixture.sameCurrency
        )
        let calculator = CashflowCalculator(calendar: shown)
        let current = calculator.number(of: try #require(shown.date(fromDay: "2026-11-27")))
        let window = calculator.months(in: MonthSpan(first: current - 2, last: current), of: history)
        let amounts: [Decimal] = [0, 300, 200]
        
        #expect(window.map(\.outgoing.amount) == amounts)
        #expect(window.map { shown.dayString(from: $0.start) } == ["2026-09-01", "2026-10-01", "2026-11-01"])
    }
}

@MainActor
struct TrendsRangeTests {
    private let current = CashflowCalculator(calendar: Fixture.calendar).number(of: Fixture.day("2026-11-27"))
    
    @Test func rangeNeverRunsBackwardsOrBeyondTwoYears() {
        let vm = TrendsRangeViewModel(span: MonthSpan(first: current - 5, last: current), current: current, historyFirst: nil, isPremium: true)
        
        vm.first = current - 40
        #expect(vm.span == MonthSpan(first: current - 40, last: current - 17))
        
        vm.last = current
        #expect(vm.span == MonthSpan(first: current - 23, last: current))
        
        vm.first = current
        #expect(vm.span == MonthSpan(first: current, last: current))
        
        vm.first = current - 3
        vm.last = current - 5
        #expect(vm.span == MonthSpan(first: current - 5, last: current - 5))
    }
    
    @Test func presetIsShownAsChosen() {
        let vm = TrendsRangeViewModel(span: MonthSpan(first: current - 5, last: current), current: current, historyFirst: nil, isPremium: true)
        
        vm.select(.lastYear)
        #expect(vm.isSelected(.lastYear))
        #expect(!vm.isSelected(.yearToDate))
        #expect(vm.premiumHint == nil)
        #expect(vm.months.last == current)
    }
    
    @Test func monthsReachTheStartOfTheHistoryAndNeverTheFuture() {
        let long = TrendsRangeViewModel(span: MonthSpan(first: current - 5, last: current), current: current, historyFirst: current - 60, isPremium: true)
        let short = TrendsRangeViewModel(span: MonthSpan(first: current - 5, last: current), current: current, historyFirst: nil, isPremium: true)
        
        #expect(long.months.first == current - 60)
        #expect(long.months.last == current)
        #expect(short.months.first == current - 48)
        #expect(short.months.last == current)
        #expect(Set(long.months).count == long.months.count)
    }
    
    @Test func presetsComeOutWhole() {
        let vm = TrendsRangeViewModel(span: MonthSpan(first: current - 23, last: current), current: current, historyFirst: nil, isPremium: true)
        
        vm.select(.lastYear)
        #expect(vm.span == TrendsPreset.lastYear.span(current: current))
        
        vm.select(.yearToDate)
        #expect(vm.span == TrendsPreset.yearToDate.span(current: current))
        
        vm.first = current
        vm.last = current
        vm.select(.lastYear)
        #expect(vm.span == TrendsPreset.lastYear.span(current: current))
    }
    
    @Test func freeSheetLocksPresetsAndMonthsBeforeTheBorder() {
        let free = MonthSpan(first: current - 5, last: current)
        let vm = TrendsRangeViewModel(span: free, current: current, historyFirst: nil, isPremium: false)
        
        #expect(vm.isLocked(.lastYear))
        #expect(vm.isLocked(.yearToDate))
        #expect(vm.isLocked(month: current - 6))
        #expect(!vm.isLocked(month: current - 5))
        
        vm.select(.lastYear)
        #expect(vm.paywall == .trends)
        #expect(vm.span == free)
        
        vm.paywall = nil
        vm.first = current - 8
        #expect(vm.paywall == .trends)
        #expect(vm.span == free)
        
        vm.paywall = nil
        vm.last = current - 9
        #expect(vm.paywall == .trends)
        #expect(vm.span == MonthSpan(first: current - 5, last: current - 5))
    }
}

struct ExportChooserTests {
    @Test func emptySectionsAreNeverChosen() {
        let chooser = ExportChooser(counts: [.payments: 3, .spends: 0, .income: 12], excluded: [])
        
        #expect(chooser.chosen == [.payments, .income])
        #expect(!chooser.isAvailable(.spends))
        #expect(!chooser.isOn(.spends))
    }
    
    @Test func switchedOffSectionsStayOutAndOrderIsFixed() {
        let chooser = ExportChooser(counts: [.payments: 3, .spends: 7, .income: 12], excluded: [.payments])
        
        #expect(chooser.chosen == [.spends, .income])
        #expect(chooser.isAvailable(.payments))
        #expect(!chooser.isOn(.payments))
        #expect(ExportChooser(counts: [:], excluded: []).chosen.isEmpty)
    }
}

@MainActor
struct IncomeExportTests {
    @Test func incomeFileKeepsReceiptsOfRecurringIncomeAndSpendingStaysApart() {
        let plan = Fixture.plan(first: "2026-11-05")
        let records = [
            Fixture.record(.income, 5_000, on: "2026-10-12", note: "Кэшбэк"),
            Fixture.record(.income, 90_000, on: "2026-11-05", plan: plan, planDay: "2026-11-05"),
            Fixture.record(.spending, 300, on: "2026-11-06")
        ]
        let file = SpendExporter().file(
            for: records,
            kind: .income,
            today: Fixture.day("2026-11-28"),
            baseCode: "RUB",
            baseAmount: { $0.amount },
            category: { _ in nil }
        )
        let lines = file.text.split(separator: "\r\n")
        
        #expect(file.name == CSVBuilder().fileName(ExportSection.income.title, today: Fixture.day("2026-11-28")))
        #expect(lines.count == 3)
        #expect(lines.contains { $0.contains("2026-11-05") })
        #expect(lines.contains { $0.contains("2026-10-12") })
        #expect(!lines.contains { $0.contains("2026-11-06") })
    }
}

@MainActor
struct SkippedIncomeTests {
    private let stack = memoryStack()
    private let today = Fixture.day("2026-11-27")
    private let schedule = IncomeScheduleCalculator(calendar: Fixture.calendar)
    
    @Test func skippedIncomeComesBackToExpected() throws {
        let incomes = SpendStore(stack: stack, kind: .income)
        let plans = IncomePlanStore(stack: stack, incomes: incomes)
        let service = IncomePlanService(plans: plans, incomes: incomes, calendar: Fixture.calendar) { $0 }
        try plans.save(Fixture.plan(first: "2026-11-05"))
        let expectation = try #require(schedule.expected(of: plans.plans, received: [], today: today).first)
        
        try service.skip(expectation)
        #expect(schedule.expected(of: plans.plans, received: [], today: today).isEmpty)
        
        try service.restore(expectation)
        #expect(schedule.expected(of: plans.plans, received: [], today: today).map(\.day) == ["2026-11-05"])
        #expect(plans.plans.first?.skippedDays.isEmpty == true)
    }
    
    @Test func restoringADayThatWasNotSkippedChangesNothing() {
        var plan = Fixture.plan(first: "2026-11-05", skipped: ["2026-10-05"])
        plan.restore(Fixture.day("2026-11-05"))
        
        #expect(plan.skippedDays == ["2026-10-05"])
    }
}

@MainActor
struct EndedPaymentTests {
    @Test func finishedPaymentHasNoNextDate() {
        let factory = PaymentItemFactory()
        let ended = Fixture.payment(first: "2026-01-15", last: "2026-06-15")
        let running = Fixture.payment(first: "2026-01-15")
        let today = Fixture.day("2026-11-27")
        
        #expect(factory.item(for: ended, today: today).dueDate == nil)
        #expect(factory.item(for: running, today: today).dueDate != nil)
    }
}
