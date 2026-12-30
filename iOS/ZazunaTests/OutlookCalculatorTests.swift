//
//  OutlookCalculatorTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

struct OutlookCalculatorTests {
    private let calculator = OutlookCalculator(calendar: Fixture.calendar)
    private let salary = Fixture.plan("Зарплата", amount: 90_000, first: "2026-12-25")
    
    private var toRubles: OutlookCalculator.Conversion {
        { Fixture.exchange($0, $1, "RUB") }
    }
    
    private func rent(_ amount: Decimal? = 9_000, first: String = "2026-01-20", code: String = "RUB") -> Payment {
        Fixture.payment(name: "Аренда", kind: .expense, amount: amount, code: code, first: first)
    }
    
    private func spend(_ amount: Decimal, _ day: String, code: String = "RUB") -> Spend {
        Fixture.record(.spending, amount, on: day, code: code)
    }
    
    private func outlook(
        balance: Decimal? = 10_000,
        correctedOn: String? = nil,
        payments: [Payment] = [],
        plans: [IncomePlan] = [],
        received: [Spend] = [],
        journal: [Spend] = [],
        today: String = "2026-12-15",
        until: String? = nil,
        amount: Decimal? = nil
    ) -> Outlook {
        calculator.outlook(
            balance: balance,
            correctedOn: correctedOn.map { Fixture.moment($0, 9) },
            payments: payments,
            plans: plans,
            received: received,
            journal: journal,
            today: Fixture.moment(today, 15),
            until: until.map(Fixture.day),
            amount: amount,
            baseCode: "RUB",
            convert: toRubles
        )
    }
    
    // MARK: - Period
    
    @Test(arguments: [
        ("2026-12-25", "2026-12-24"),
        ("2026-12-17", "2026-12-16"),
        ("2026-12-16", "2026-12-16"),
        ("2027-01-29", "2027-01-28"),
        ("2027-01-30", "2026-12-31")
    ])
    func lastsUntilTheDayBeforeTheNextIncome(first: String, until: String) {
        #expect(outlook(plans: [Fixture.plan(first: first)]).until == Fixture.day(until))
    }
    
    @Test func aPaydayTomorrowIsTheNextIncome() {
        let outlook = outlook(payments: [rent(first: "2026-01-16")], plans: [Fixture.plan(first: "2026-12-16")])
        
        #expect(outlook.days == 1)
        #expect(outlook.incomes.map(\.date) == Fixture.days("2026-12-16"))
        #expect(outlook.forecast?.plain == Outlook.Path(lowest: 1_000, lowestDay: Fixture.day("2026-12-16"), end: 91_000))
    }
    
    @Test(arguments: [("2026-12-15", "2026-12-31", 16), ("2026-12-24", "2026-12-31", 7), ("2026-12-25", "2027-01-31", 37), ("2026-12-31", "2027-01-31", 31)])
    func withoutIncomeLastsUntilTheEndOfTheMonth(today: String, until: String, days: Int) {
        let outlook = outlook(today: today)
        
        #expect(outlook.until == Fixture.day(until))
        #expect(outlook.days == days)
    }
    
    @Test func askedDayWinsUnlessItIsNotAhead() {
        #expect(outlook(plans: [salary], until: "2027-02-10").until == Fixture.day("2027-02-10"))
        #expect(outlook(plans: [salary], until: "2026-12-16").days == 1)
        #expect(outlook(plans: [salary], until: "2026-12-15").until == Fixture.day("2026-12-24"))
        #expect(outlook(plans: [salary], until: "2026-11-01").until == Fixture.day("2026-12-24"))
    }
    
    @Test func farDayIsCutToAYear() {
        let outlook = outlook(until: "2030-01-01")
        
        #expect(outlook.days == 366)
        #expect(outlook.until == Fixture.day("2027-12-16"))
    }
    
    @Test(arguments: ["2027-04-28", "2027-04-29", "2027-04-30"])
    func missingMidnightNeitherAddsNorLosesADay(today: String) throws {
        var cairo = Calendar(identifier: .gregorian)
        cairo.timeZone = try #require(TimeZone(identifier: "Africa/Cairo"))
        
        let start = try #require(cairo.date(fromDay: today))
        let first = try #require(cairo.date(byAdding: .day, value: -13, to: start))
        let until = try #require(cairo.date(byAdding: .day, value: 10, to: start))
        let coffee = Payment(name: "Кофе", amount: 1, currencyCode: "RUB", cycle: .daily, firstBillDate: first)
        let outlook = OutlookCalculator(calendar: cairo).outlook(
            balance: 100,
            correctedOn: nil,
            payments: [coffee],
            plans: [],
            received: [],
            journal: [Spend(amount: 14, currencyCode: "RUB", day: first)],
            today: start,
            until: until,
            baseCode: "RUB",
            convert: toRubles
        )
        
        #expect(outlook.days == 10)
        #expect(outlook.payments.count == 10)
        #expect(outlook.pace?.perDay == 1)
    }
    
    // MARK: - Walk
    
    @Test func lowestPointIsFoundInTheMiddle() {
        let outlook = outlook(payments: [rent()], plans: [salary], until: "2026-12-31")
        
        #expect(outlook.forecast?.plain == Outlook.Path(lowest: 1_000, lowestDay: Fixture.day("2026-12-20"), end: 91_000))
        #expect(outlook.payments.map(\.date) == Fixture.days("2026-12-20"))
        #expect(outlook.incomes.map(\.date) == Fixture.days("2026-12-25"))
        #expect(outlook.unmarked.isEmpty)
    }
    
    @Test func paymentLeavesBeforeTheIncomeOfTheSameDay() {
        let outlook = outlook(balance: 5_000, payments: [rent(first: "2026-01-25")], plans: [salary], until: "2026-12-31")
        
        #expect(outlook.forecast?.plain == Outlook.Path(lowest: -4_000, lowestDay: Fixture.day("2026-12-25"), end: 86_000))
    }
    
    @Test func withoutPaymentsTheLowestPointIsToday() {
        let forecast = outlook(plans: [salary]).forecast
        
        #expect(forecast?.plain == Outlook.Path(lowest: 10_000, lowestDay: Fixture.day("2026-12-15"), end: 10_000))
        #expect(forecast?.usual == nil)
        #expect(forecast?.verdict.fit == .yes)
    }
    
    @Test func todaysChargeHasAlreadyLeft() {
        let outlook = outlook(payments: [rent(first: "2026-01-15")], until: "2027-01-20")
        
        #expect(outlook.payments.map(\.date) == Fixture.days("2027-01-15"))
        #expect(outlook.forecast?.plain.end == 1_000)
    }
    
    @Test func chargeTakesItsMarkedPriceAndPausesAreSkipped() {
        var marked = rent()
        marked.setPaidAmount(9_500, on: Fixture.day("2026-12-20"))
        var paused = rent(400)
        paused.pauses = [PausePeriod(start: Fixture.day("2026-12-01"))]
        
        let outlook = outlook(payments: [marked, paused], until: "2026-12-31")
        
        #expect(outlook.payments.map(\.amount) == [9_500])
        #expect(outlook.forecast?.plain.lowest == 500)
    }
    
    @Test func freeADayHoldsUntilTheIncomeComes() {
        let toPayday = outlook(payments: [rent()], plans: [salary])
        let pastPayday = outlook(payments: [rent()], plans: [salary], until: "2026-12-31")
        
        #expect(toPayday.forecast?.freePerDay == 1_000 / Decimal(9))
        #expect(pastPayday.forecast?.freePerDay == 100)
        #expect(outlook(balance: 5_000, payments: [rent()]).forecast?.freePerDay == 0)
    }
    
    @Test func endAgreesWithTheBalanceOfThatDay() {
        let start = BalanceRecord(amount: 10_000, currencyCode: "RUB", now: Fixture.moment("2026-12-15", 9), calendar: Fixture.calendar)
        let payments = [rent(), Fixture.payment(amount: 10, code: "USD", cycle: .weekly, first: "2026-12-01")]
        let receipt = Fixture.record(.income, 90_000, on: "2026-12-25", plan: salary, planDay: "2026-12-25", planAmount: 90_000)
        let later = BalanceCalculator(calendar: Fixture.calendar).summary(
            records: [start],
            payments: payments,
            spends: [],
            incomes: [receipt],
            today: Fixture.day("2027-01-20"),
            baseCode: "RUB",
            convert: toRubles
        )
        
        #expect(outlook(payments: payments, plans: [salary], until: "2027-01-20").forecast?.plain.end == later?.amount)
    }
    
    // MARK: - What is missing
    
    @Test func flowsWithoutAnAmountOrARateAreNamedAndNotCounted() {
        let payments = [rent(), rent(nil, first: "2026-01-21"), rent(50, first: "2026-01-22", code: "GEL")]
        let outlook = outlook(payments: payments, plans: [Fixture.plan(amount: nil, first: "2026-12-25")], until: "2026-12-31")
        
        #expect(outlook.payments.count == 3)
        #expect(outlook.payments.filter { $0.amount == nil }.map(\.date) == Fixture.days("2026-12-21"))
        #expect(calculator.summary(of: outlook.payments) == CostSummary(amount: 9_000, excludedCount: 1))
        #expect(calculator.summary(of: outlook.incomes) == CostSummary())
        #expect(outlook.forecast?.plain.end == 1_000)
    }
    
    @Test func withoutTheBalanceOnlyPaymentsAndIncomesAreLeft() {
        let outlook = outlook(balance: nil, payments: [rent()], plans: [salary], until: "2026-12-31", amount: 500)
        
        #expect(outlook.forecast == nil)
        #expect(calculator.summary(of: outlook.payments).amount == 9_000)
        #expect(calculator.summary(of: outlook.incomes).amount == 90_000)
    }
    
    // MARK: - Usual pace
    
    @Test func twelveDaysOfRecordsGiveNoPace() {
        #expect(outlook(journal: [spend(700, "2026-12-04"), spend(700, "2026-12-10")]).pace == nil)
        #expect(outlook().pace == nil)
    }
    
    @Test func paceDividesByTheDaysSinceTheFirstRecord() {
        let outlook = outlook(plans: [salary], journal: [spend(700, "2026-12-02"), spend(700, "2026-12-10")])
        
        #expect(outlook.pace == Outlook.Pace(perDay: 100, excludedCount: 0, large: []))
        #expect(outlook.forecast?.usual == Outlook.Path(lowest: 9_100, lowestDay: Fixture.day("2026-12-24"), end: 9_100))
        #expect(outlook.forecast?.plain.end == 10_000)
    }
    
    @Test func paceLooksAtTheLastNinetyDays() {
        let journal = [spend(500, "2026-01-05"), spend(500, "2026-09-16"), spend(4_500, "2026-09-17"), spend(4_500, "2026-12-15")]
        
        #expect(outlook(journal: journal).pace?.perDay == 100)
        #expect(outlook(journal: [spend(500, "2026-01-05")]).pace == nil)
    }
    
    @Test func anOldRecordTellsAQuietQuarterFromANewJournal() {
        let recent = [spend(4_500, "2026-12-14"), spend(4_500, "2026-12-15")]
        
        #expect(outlook(journal: [spend(500, "2026-01-05")] + recent).pace?.perDay == 100)
        #expect(outlook(journal: recent).pace == nil)
    }
    
    @Test func largePurchaseIsLeftOutAndNamed() {
        let usual = Array(repeating: spend(100, "2026-12-06"), count: 9)
        let laptop = spend(1_001, "2026-12-06")
        let start = spend(100, "2026-12-02")
        
        #expect(outlook(journal: usual + [start, laptop]).pace == Outlook.Pace(perDay: 1_000 / Decimal(14), excludedCount: 0, large: [laptop]))
        #expect(outlook(journal: usual + [start, spend(1_000, "2026-12-06")]).pace?.large.isEmpty == true)
        #expect(outlook(journal: usual.prefix(7) + [start, laptop]).pace?.large.isEmpty == true)
    }
    
    @Test func paceNamesRecordsWithoutARate() {
        let journal = [spend(10, "2026-12-02", code: "USD"), spend(500, "2026-12-03"), spend(5, "2026-12-04", code: "GEL")]
        
        #expect(outlook(journal: journal).pace == Outlook.Pace(perDay: 100, excludedCount: 1, large: []))
        #expect(outlook(journal: [spend(5, "2026-12-01", code: "GEL")]).pace == nil)
    }
    
    // MARK: - Purchase
    
    @Test func purchaseIsJudgedOnTheLowestPoint() {
        let fits = outlook(payments: [rent()], plans: [salary], amount: 1_000)
        let misses = outlook(payments: [rent()], plans: [salary], amount: 1_001)
        
        #expect(fits.forecast?.verdict == Outlook.Verdict(lowest: 0, shortBy: nil, fit: .yes))
        #expect(misses.forecast?.verdict == Outlook.Verdict(lowest: -1, shortBy: 1, fit: .no))
    }
    
    @Test func purchaseCountsTheUsualSpending() {
        let journal = [spend(700, "2026-12-02"), spend(700, "2026-12-10")]
        
        #expect(outlook(plans: [salary], journal: journal, amount: 9_100).forecast?.verdict.fit == .yes)
        #expect(outlook(plans: [salary], journal: journal, amount: 9_500).forecast?.verdict == Outlook.Verdict(lowest: -400, shortBy: 400, fit: .no))
    }
    
    @Test func purchaseThatRestsOnAnExpectedIncomeSaysSo() {
        let early = Fixture.plan("Аванс", amount: 90_000, first: "2026-12-18")
        let outlook = outlook(payments: [rent(30_000)], plans: [early], until: "2026-12-31", amount: 500)
        
        #expect(outlook.forecast?.verdict == Outlook.Verdict(lowest: 9_500, shortBy: nil, fit: .onlyWithIncome))
    }
    
    @Test func shortageInTheMiddleIsNotHiddenByALateIncome() {
        let late = Fixture.plan("Зарплата", amount: 90_000, first: "2026-12-28")
        let outlook = outlook(balance: 1_000, payments: [rent(3_000)], plans: [late], until: "2026-12-31", amount: 500)
        
        #expect(outlook.forecast?.plain.end == 88_000)
        #expect(outlook.forecast?.verdict == Outlook.Verdict(lowest: -2_500, shortBy: 2_500, fit: .no))
    }
    
    // MARK: - Unmarked income
    
    @Test(arguments: ["2026-12-10", "2026-12-15"])
    func salaryNotMarkedIsNamedAndThePurchaseRestsOnIt(day: String) {
        let outlook = outlook(balance: 1_000, plans: [Fixture.plan(first: day)], amount: 5_000)
        
        #expect(outlook.unmarked.map(\.date) == [Fixture.day(day)])
        #expect(outlook.unmarked.map(\.amount) == [90_000])
        #expect(outlook.incomes.isEmpty)
        #expect(outlook.forecast?.plain.lowest == 1_000)
        #expect(outlook.forecast?.verdict == Outlook.Verdict(lowest: -4_000, shortBy: 4_000, fit: .onlyWithIncome))
    }
    
    @Test func receivedSalaryIsNeitherExpectedNorUnmarked() {
        let plan = Fixture.plan(first: "2026-12-10")
        let received = Fixture.record(.income, 90_000, on: "2026-12-11", plan: plan, planDay: "2026-12-10")
        let outlook = outlook(plans: [plan], received: [received])
        
        #expect(outlook.unmarked.isEmpty)
        #expect(outlook.until == Fixture.day("2027-01-09"))
    }
    
    @Test func balanceCorrectedAfterTheSalaryAlreadyKnowsIt() {
        let plan = Fixture.plan(first: "2026-12-10")
        
        #expect(outlook(correctedOn: "2026-12-10", plans: [plan]).unmarked.count == 1)
        #expect(outlook(balance: 1_000, correctedOn: "2026-12-12", plans: [plan], amount: 5_000).forecast?.verdict.fit == .no)
        #expect(outlook(correctedOn: "2026-12-12", plans: [plan]).unmarked.isEmpty)
    }
}
