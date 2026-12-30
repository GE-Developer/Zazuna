//
//  IncomeScheduleTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

struct IncomeScheduleTests {
    private let schedule = IncomeScheduleCalculator(calendar: Fixture.calendar)
    private let today = Fixture.day("2026-11-27")
    
    private func received(_ plan: IncomePlan, _ day: String, amount: Decimal = 90_000, on date: String? = nil) -> Spend {
        Fixture.record(.income, amount, on: date ?? day, plan: plan, planDay: day, planAmount: plan.amount)
    }
    
    @Test func monthShowsOnlyOpenDaysOfThisMonth() {
        let salary = Fixture.plan("Зарплата", first: "2026-09-05")
        let advance = Fixture.plan("Аванс", amount: 40_000, first: "2026-09-20")
        let expected = schedule.expected(of: [salary, advance], received: [received(salary, "2026-11-05")], today: today)
        
        #expect(expected.map(\.plan.name) == ["Аванс"])
        #expect(expected.map(\.date) == Fixture.days("2026-11-20"))
        #expect(expected.map(\.day) == ["2026-11-20"])
    }
    
    @Test func earlierMonthsAreForgottenAndLaterOnesWait() {
        let salary = Fixture.plan(first: "2026-09-05")
        let future = Fixture.plan("Бонус", first: "2026-12-01")
        
        #expect(schedule.expected(of: [salary, future], received: [], today: today).map(\.date) == Fixture.days("2026-11-05"))
    }
    
    @Test func rangeCrossesMonthsAndKeepsOnlyOpenDays() {
        let salary = Fixture.plan("Зарплата", first: "2026-09-05", skipped: ["2027-01-05"])
        let advance = Fixture.plan("Аванс", amount: 40_000, first: "2026-09-20", order: 1)
        let expected = schedule.expected(
            of: [advance, salary],
            received: [received(advance, "2026-12-20", on: "2026-11-26")],
            from: Fixture.day("2026-11-20"),
            until: Fixture.day("2027-02-05")
        )
        
        #expect(expected.map(\.day) == ["2026-11-20", "2026-12-05", "2027-01-20"])
        #expect(expected.map(\.plan.name) == ["Аванс", "Зарплата", "Аванс"])
    }
    
    @Test func skippedDayIsNotExpected() {
        let skipped = Fixture.plan("Зарплата", first: "2026-09-05", skipped: ["2026-11-05"])
        
        #expect(schedule.expected(of: [skipped], received: [], today: today).isEmpty)
    }
    
    @Test func monthEndsOnItsLastDay() {
        let biweekly = Fixture.plan("Фриланс", cycle: .biweekly, first: "2026-11-02")
        let lastDay = Fixture.plan("Проценты", first: "2026-01-31", order: 1)
        let expected = schedule.expected(of: [biweekly, lastDay], received: [], today: today)
        
        #expect(expected.map(\.date) == Fixture.days("2026-10-31", "2026-11-02", "2026-11-16", "2026-11-30", "2026-11-30"))
        #expect(expected.map(\.plan.name).suffix(2) == ["Фриланс", "Проценты"])
    }
    
    @Test func sameDayFollowsThePlanOrder() {
        let second = Fixture.plan("Б", first: "2026-11-10", order: 1)
        let first = Fixture.plan("А", first: "2026-11-10", order: 0)
        
        #expect(schedule.expected(of: [second, first], received: [], today: today).map(\.plan.name) == ["А", "Б"])
    }
    
    @Test func receiptMadeEarlyClosesThePlannedDay() {
        let salary = Fixture.plan(first: "2026-09-05")
        let early = received(salary, "2026-11-05", on: "2026-10-31")
        let otherPlan = received(Fixture.plan(first: "2026-09-05"), "2026-11-05")
        
        #expect(schedule.expected(of: [salary], received: [early], today: today).isEmpty)
        #expect(schedule.expected(of: [salary], received: [otherPlan], today: today).count == 1)
    }
    
    @Test func receiptIsIncomeOfTodayLinkedToThePlannedDayAndAmount() {
        var plan = Fixture.plan("Поддержка сайта", amount: 25_000, code: "USD", first: "2026-09-28")
        plan.categoryID = UUID()
        let receipt = schedule.receipt(for: ExpectedIncome(plan: plan, date: Fixture.day("2026-11-28")), today: today)
        
        #expect(receipt.kind == .income)
        #expect(receipt.amount == 25_000)
        #expect(receipt.currencyCode == "USD")
        #expect(receipt.day == today)
        #expect(receipt.categoryID == plan.categoryID)
        #expect(receipt.note == "Поддержка сайта")
        #expect(receipt.planID == plan.id)
        #expect(receipt.planDay == "2026-11-28")
        #expect(receipt.planAmount == 25_000)
    }
    
    @Test func knownAmountIsReadyAndUnknownAmountNeedsTheForm() {
        let known = ExpectedIncome(plan: Fixture.plan(amount: 40_000), date: Fixture.day("2026-11-20"))
        let unknown = ExpectedIncome(plan: Fixture.plan(amount: nil), date: Fixture.day("2026-11-05"))
        
        guard
            case .ready(let ready) = schedule.outcome(for: known, today: today),
            case .needsAmount(let draft) = schedule.outcome(for: unknown, today: today)
        else {
            Issue.record("Only an unknown amount opens the form")
            return
        }
        
        #expect(ready.amount == 40_000)
        #expect(ready.planDay == "2026-11-20")
        #expect(ready.planAmount == 40_000)
        #expect(draft.amount == 0)
        #expect(draft.planDay == "2026-11-05")
        #expect(draft.planAmount == nil)
    }
    
    @Test func nextDateSkipsReceivedAndSkippedDays() {
        let plan = Fixture.plan(first: "2026-09-27", skipped: ["2026-12-27"])
        
        #expect(schedule.nextDate(of: plan, received: [], today: today) == Fixture.day("2026-11-27"))
        #expect(schedule.nextDate(of: plan, received: [received(plan, "2026-11-27")], today: today) == Fixture.day("2027-01-27"))
        #expect(schedule.nextDate(of: Fixture.plan(paused: "2026-11-01"), received: [], today: today) == nil)
    }
    
    @Test func aNamedDayPicksTheNearestPlannedDayOpenOrClosed() {
        let salary = Fixture.plan(first: "2026-09-10", skipped: ["2026-10-10"])
        let weekly = Fixture.plan("Смена", cycle: .weekly, first: "2026-10-05")
        let paused = Fixture.plan("Смена", cycle: .weekly, first: "2026-10-05", paused: "2026-11-09")
        let receipts = [received(salary, "2026-11-10")]
        let nearest: (String, IncomePlan) -> Date? = { schedule.day(nearestTo: Fixture.day($0), of: $1, received: receipts) }
        
        #expect(nearest("2026-11-12", salary) == Fixture.day("2026-11-10"))
        #expect(nearest("2026-10-12", salary) == Fixture.day("2026-10-10"))
        #expect(nearest("2026-12-08", salary) == Fixture.day("2026-12-10"))
        #expect(nearest("2026-11-25", salary) == Fixture.day("2026-11-10"))
        #expect(nearest("2026-08-05", salary) == nil)
        #expect(nearest("2026-11-19", weekly) == Fixture.day("2026-11-16"))
        #expect(nearest("2026-11-23", paused) == nil)
    }
    
    @Test func aNamedDayOfAPaymentStopsAtTheGivenEnd() {
        let netflix = Fixture.payment(first: "2026-01-20")
        let nearest: (String) -> Date? = { schedule.day(nearestTo: Fixture.day($0), of: netflix, until: Fixture.day("2026-11-28")) }
        
        #expect(nearest("2026-11-27") == Fixture.day("2026-11-20"))
        #expect(nearest("2026-12-18") == Fixture.day("2026-11-20"))
        #expect(nearest("2026-12-20") == nil)
    }
    
    @Test func historyShowsEveryStatusNewestFirst() {
        let plan = Fixture.plan(first: "2026-07-05", skipped: ["2026-08-05"])
        let history = schedule.history(
            of: plan,
            received: [received(plan, "2026-07-05"), received(plan, "2026-09-05", amount: 87_500), received(Fixture.plan(), "2026-10-05")],
            today: today
        )
        
        #expect(history.map(\.date) == Fixture.days("2026-12-05", "2026-11-05", "2026-10-05", "2026-09-05", "2026-08-05", "2026-07-05"))
        #expect(history.map(\.status) == [.expected, .expected, .missed, .receivedOther, .skipped, .received])
        #expect(history.map(\.amount) == [90_000, 90_000, 90_000, 87_500, 90_000, 90_000])
        #expect(history.compactMap(\.spend).count == 2)
    }
    
    @Test func changedPlanAmountKeepsThePastAsReceived() {
        let before = Fixture.plan(first: "2026-10-05")
        var after = before
        after.amount = 100_000
        after.currencyCode = "USD"
        let receipt = received(before, "2026-10-05")
        
        #expect(schedule.history(of: after, received: [receipt], today: today).last?.status == .received)
        #expect(schedule.history(of: after, received: [received(before, "2026-10-05", amount: 80_000)], today: today).last?.status == .receivedOther)
    }
    
    @Test func receiptWithoutAPlannedAmountIsTakenAsIs() {
        let plan = Fixture.plan(first: "2026-10-05")
        let receipt = Fixture.record(.income, 12_345, on: "2026-10-05", plan: plan, planDay: "2026-10-05")
        
        #expect(schedule.history(of: plan, received: [receipt], today: today).last?.status == .received)
    }
    
    @Test func expectedSumCountsUnknownAmountsAndMissingRates() {
        let expected = [
            ExpectedIncome(plan: Fixture.plan(amount: 25_000), date: today),
            ExpectedIncome(plan: Fixture.plan(amount: 100, code: "USD"), date: today),
            ExpectedIncome(plan: Fixture.plan(amount: 7, code: "ZZZ"), date: today),
            ExpectedIncome(plan: Fixture.plan(amount: nil), date: today)
        ]
        let summary = schedule.summary(of: expected, baseCode: "RUB") { Fixture.exchange($0, $1, "RUB") }
        
        #expect(summary == CostSummary(amount: 34_000, excludedCount: 1))
    }
    
    @Test func planAndPaymentShareOneRecurrence() {
        let recurrence = RecurrenceCalculator(calendar: Fixture.calendar)
        let plan = Fixture.plan(cycle: .quarterly, first: "2026-01-31")
        let payment = Fixture.payment(cycle: .quarterly, first: "2026-01-31")
        let start = Fixture.day("2026-01-01")
        let end = Fixture.day("2027-01-01")
        
        #expect(recurrence.dueDates(for: plan, from: start, until: end) == recurrence.dueDates(for: payment, from: start, until: end))
        #expect(recurrence.dueDates(for: plan, from: start, until: end) == Fixture.days("2026-01-31", "2026-04-30", "2026-07-31", "2026-10-31"))
        #expect(payment.firstDate == payment.firstBillDate)
        #expect(Fixture.payment(last: "2026-05-15").lastDate == Fixture.day("2026-05-15"))
        #expect(plan.lastDate == nil)
        #expect(recurrence.remainingDueDates(for: plan, from: start) == nil)
    }
    
    @Test func laterShowsTheNextOpenDateAndPausedSourcesHaveNone() {
        let salary = Fixture.plan(first: "2026-09-05")
        let side = Fixture.plan("Подработка", amount: 5_000, cycle: .weekly, first: "2026-11-05")
        var paused = Fixture.plan("Аренда", amount: 30_000, first: "2026-09-10")
        paused.togglePause(today: Fixture.day("2026-11-01"))
        let today = Fixture.day("2026-11-28")
        
        #expect(schedule.nextDate(of: salary, received: [received(salary, "2026-11-05")], today: today) == Fixture.day("2026-12-05"))
        #expect(schedule.nextDate(of: side, received: [], today: today) == Fixture.day("2026-12-03"))
        #expect(schedule.nextDate(of: paused, received: [], today: today) == nil)
    }
    
    @Test func incomeDueOnTheLastDayCanStillBeMarkedOnTheFirst() {
        let salary = Fixture.plan(first: "2026-01-31")
        let firstOfDecember = Fixture.day("2026-12-01")
        let open = schedule.expected(of: [salary], received: [], today: firstOfDecember)
        let history = schedule.history(of: salary, received: [], today: firstOfDecember)
        
        #expect(open.map(\.day).contains("2026-11-30"))
        #expect(history.contains { $0.status == .expected && $0.date == Fixture.day("2026-11-30") })
    }
    
    @Test func receiptOfADeletedPlanNoLongerClosesAnyDay() {
        let salary = Fixture.plan(first: "2026-09-05")
        var orphan = received(salary, "2026-11-05")
        orphan.planID = nil
        orphan.planDay = nil
        
        #expect(schedule.expected(of: [salary], received: [orphan], today: today).map(\.day) == ["2026-11-05"])
    }
    
    @Test func weeklyIncomeWithoutAmountListsEveryOpenDayAndAddsNothing() {
        let tips = Fixture.plan("Чаевые", amount: nil, cycle: .weekly, first: "2026-11-02")
        let open = schedule.expected(of: [tips], received: [received(tips, "2026-11-09")], today: today)
        let summary = schedule.summary(of: open, baseCode: "RUB", convert: Fixture.sameCurrency)
        
        #expect(open.map(\.day) == ["2026-11-02", "2026-11-16", "2026-11-23", "2026-11-30"])
        #expect(summary == CostSummary())
    }
}

struct IncomePauseTests {
    private let schedule = IncomeScheduleCalculator(calendar: Fixture.calendar)
    private let today = Fixture.day("2026-11-27")
    
    @Test func closedPauseKeepsItsDaysOutOfExpectationsAndHistory() {
        var plan = Fixture.plan(first: "2026-09-05")
        plan.pauses = [PausePeriod(start: Fixture.day("2026-10-01"), end: Fixture.day("2026-11-20"))]
        let received = [Fixture.record(.income, 90_000, on: "2026-09-05", plan: plan, planDay: "2026-09-05", planAmount: 90_000)]
        let history = schedule.history(of: plan, received: received, today: today)
        
        #expect(schedule.expected(of: [plan], received: received, today: today).isEmpty)
        #expect(schedule.nextDate(of: plan, received: received, today: today) == Fixture.day("2026-12-05"))
        #expect(history.map(\.date) == Fixture.days("2026-12-05", "2026-09-05"))
        #expect(history.map(\.status) == [.expected, .received])
    }
    
    @Test func openPauseStopsOnlyTheDaysFromItsStart() {
        let plan = Fixture.plan("Фриланс", cycle: .biweekly, first: "2026-11-02", paused: "2026-11-10")
        
        #expect(schedule.expected(of: [plan], received: [], today: today).map(\.date) == Fixture.days("2026-11-02"))
        #expect(schedule.nextDate(of: plan, received: [], today: today) == nil)
    }
    
    @Test func pausedDaysAreNotInTheForecast() {
        var plan = Fixture.plan(amount: 40_000, first: "2026-09-20")
        plan.pauses = [PausePeriod(start: Fixture.day("2026-11-15"), end: Fixture.day("2026-11-25"))]
        let received = ["2026-09-20", "2026-10-20"].map { Fixture.record(.income, 40_000, on: $0, plan: plan, planDay: $0, planAmount: 40_000) }
        let expected = schedule.expected(of: [plan], received: received, today: today)
        
        #expect(schedule.summary(of: expected, baseCode: "RUB", convert: Fixture.sameCurrency) == CostSummary())
    }
    
    @Test func togglingRemembersEveryPausePeriod() {
        var plan = Fixture.plan()
        plan.togglePause(today: Fixture.day("2026-10-01"))
        plan.togglePause(today: Fixture.day("2026-11-20"))
        plan.togglePause(today: Fixture.day("2026-11-25"))
        
        #expect(plan.isArchived)
        #expect(plan.pauses == [
            PausePeriod(start: Fixture.day("2026-10-01"), end: Fixture.day("2026-11-20")),
            PausePeriod(start: Fixture.day("2026-11-25"))
        ])
    }
    
    private func receipts(_ plan: IncomePlan, _ days: String...) -> [Spend] {
        days.map { Fixture.record(.income, 90_000, on: $0, plan: plan, planDay: $0, planAmount: plan.amount) }
    }
    
    @Test func pausedSourceKeepsWhatWasDueBeforeThePauseEverywhere() {
        var salary = Fixture.plan(first: "2026-09-05")
        let received = receipts(salary, "2026-09-05", "2026-10-05")
        salary.togglePause(today: Fixture.day("2026-11-10"))
        let expected = schedule.expected(of: [salary], received: received, today: today)
        let history = schedule.history(of: salary, received: received, today: today)
        let amount: Decimal = 90_000
        
        #expect(salary.isArchived)
        #expect(expected.map(\.day) == ["2026-11-05"])
        #expect(schedule.summary(of: expected, baseCode: "RUB", convert: Fixture.sameCurrency) == CostSummary(amount: amount))
        #expect(history.first?.date == Fixture.day("2026-11-05"))
        #expect(history.first?.status == .expected)
        #expect(schedule.nextDate(of: salary, received: received, today: today) == nil)
    }
    
    @Test func incomeDueBeforeThePauseWaitsUntilItIsMarkedOrSkipped() {
        var salary = Fixture.plan(first: "2026-09-05")
        let received = receipts(salary, "2026-09-05", "2026-10-05")
        salary.togglePause(today: Fixture.day("2026-11-10"))
        var skipped = salary
        skipped.skip(Fixture.day("2026-11-05"))
        let january = Fixture.day("2027-01-20")
        
        #expect(schedule.expected(of: [salary], received: received, today: january).map(\.day) == ["2026-11-05"])
        #expect(schedule.expected(of: [salary], received: received + receipts(salary, "2026-11-05"), today: january).isEmpty)
        #expect(schedule.expected(of: [skipped], received: received, today: january).isEmpty)
    }
    
    @Test func daysOfAPauseAreNeitherExpectedNorMissed() {
        let side = Fixture.plan("Подработка", amount: 5_000, cycle: .weekly, first: "2026-11-05", paused: "2026-11-10")
        let history = schedule.history(of: side, received: [], today: today)
        
        #expect(schedule.expected(of: [side], received: [], today: today).map(\.day) == ["2026-11-05"])
        #expect(history.map(\.date) == Fixture.days("2026-11-05"))
        #expect(history.map(\.status) == [.expected])
    }
    
    @Test func afterThePauseTheEarlierIncomeWaitsForTheNextRealOne() {
        var salary = Fixture.plan(first: "2026-09-05")
        salary.pauses = [PausePeriod(start: Fixture.day("2026-11-10"), end: Fixture.day("2026-12-20"))]
        let received = receipts(salary, "2026-09-05", "2026-10-05")
        
        #expect(schedule.expected(of: [salary], received: received, today: Fixture.day("2026-12-28")).map(\.day) == ["2026-11-05"])
        #expect(schedule.expected(of: [salary], received: received, today: Fixture.day("2027-01-06")).map(\.day) == ["2027-01-05"])
    }
}

struct IncomeRescheduleTests {
    private let schedule = IncomeScheduleCalculator(calendar: Fixture.calendar)
    private let today = Fixture.day("2026-11-27")
    
    private func received(_ plan: IncomePlan, _ day: String) -> Spend {
        Fixture.record(.income, 90_000, on: day, plan: plan, planDay: day, planAmount: plan.amount)
    }
    
    private func stored(_ receipts: [Spend], after moved: [Spend]) -> [Spend] {
        receipts.map { receipt in moved.first { $0.id == receipt.id } ?? receipt }
    }
    
    @Test func movingTheFifthToTheTenthMovesEveryReceipt() {
        let before = Fixture.plan(first: "2026-09-05")
        var after = before
        after.firstDate = Fixture.day("2026-09-10")
        let receipts = ["2026-09-05", "2026-10-05", "2026-11-05"].map { received(before, $0) }
        let moved = schedule.rescheduled(after, received: receipts).moved
        
        #expect(moved.map(\.planDay) == ["2026-09-10", "2026-10-10", "2026-11-10"])
        #expect(moved.map(\.id) == receipts.map(\.id))
        #expect(schedule.expected(of: [after], received: receipts, today: today).map(\.day) == ["2026-11-10"])
        #expect(schedule.expected(of: [after], received: moved, today: today).isEmpty)
    }
    
    @Test func monthlyBecomingBiweeklyKeepsReceiptsOnTheNearestDays() {
        let before = Fixture.plan(first: "2026-09-05")
        var after = before
        after.cycle = .biweekly
        let receipts = [received(before, "2026-10-05"), received(before, "2026-11-05")]
        let moved = schedule.rescheduled(after, received: receipts).moved
        
        #expect(moved.map(\.planDay) == ["2026-10-03", "2026-10-31"])
        #expect(schedule.expected(of: [after], received: moved, today: today).map(\.day) == ["2026-11-14", "2026-11-28"])
    }
    
    @Test func twoReceiptsNeverShareADayAndTheNextOneStaysOpen() {
        let before = Fixture.plan("Фриланс", cycle: .biweekly, first: "2026-11-02")
        var after = before
        after.cycle = .monthly
        after.firstDate = Fixture.day("2026-10-10")
        let receipts = [received(before, "2026-11-02"), received(before, "2026-11-16")]
        let stored = stored(receipts, after: schedule.rescheduled(after, received: receipts).moved)
        let history = schedule.history(of: after, received: stored, today: today)
        
        #expect(stored.map(\.planDay) == ["2026-11-02", "2026-11-10"])
        #expect(schedule.expected(of: [after], received: stored, today: today).isEmpty)
        #expect(schedule.nextDate(of: after, received: stored, today: today) == Fixture.day("2026-12-10"))
        #expect(history.filter { $0.status == .received }.map(\.date) == Fixture.days("2026-11-10", "2026-11-02"))
        #expect(Set(history.map(\.id)).count == history.count)
    }
    
    @Test func skippedDaysMoveAndUntouchedScheduleMovesNothing() {
        let before = Fixture.plan(first: "2026-09-05", skipped: ["2026-11-05"])
        var after = before
        after.firstDate = Fixture.day("2026-09-10")
        
        #expect(schedule.rescheduled(after, received: []).plan.skippedDays == ["2026-11-10"])
        #expect(schedule.rescheduled(before, received: [received(before, "2026-10-05")]).moved.isEmpty)
        #expect(schedule.rescheduled(before, received: []).plan == before)
    }
    
    @Test func aLongerCycleNeverMovesAPastDayToTheNextIncome() {
        let before = Fixture.plan(first: "2026-09-05", skipped: ["2026-11-05"])
        let now = Fixture.moment("2026-11-20", 15)
        var after = before
        after.cycle = .quarterly
        let receipts = ["2026-09-05", "2026-10-05", "2026-11-05"].map { received(before, $0) }
        let result = schedule.rescheduled(after, received: receipts, notAfter: now)
        let stored = stored(receipts, after: result.moved)
        
        #expect(stored.map(\.planDay) == ["2026-09-05", "2026-10-05", "2026-11-05"])
        #expect(result.plan.skippedDays == ["2026-11-05"])
        #expect(schedule.nextDate(of: result.plan, received: stored, today: now) == Fixture.day("2026-12-05"))
        #expect(schedule.expected(of: [result.plan], received: stored, today: Fixture.day("2026-12-01")).map(\.day) == ["2026-12-05"])
    }
    
    @Test func movingTheFirstDateForwardKeepsOlderReceiptsOnTheirDays() {
        let before = Fixture.plan(first: "2026-01-10")
        var after = before
        after.firstDate = Fixture.day("2026-11-25")
        let receipts = ["2026-08-10", "2026-09-10", "2026-10-10", "2026-11-10"].map { received(before, $0) }
        let moved = schedule.rescheduled(after, received: receipts).moved
        let stored = stored(receipts, after: moved)
        let history = schedule.history(of: after, received: stored, today: today)
        
        #expect(moved.map(\.planDay) == ["2026-11-25"])
        #expect(history.filter { $0.status == .received }.map(\.date) == Fixture.days("2026-11-25", "2026-10-10", "2026-09-10", "2026-08-10"))
    }
    
    @Test func movingTheStartIntoTheFutureDoesNotMarkItReceivedInAdvance() {
        let before = Fixture.plan(first: "2026-09-05")
        var after = before
        after.firstDate = Fixture.day("2026-12-15")
        let receipts = ["2026-10-05", "2026-11-05"].map { received(before, $0) }
        let moved = schedule.rescheduled(after, received: receipts).moved
        let stored = stored(receipts, after: moved)
        let december = Fixture.day("2026-12-01")
        
        #expect(schedule.expected(of: [after], received: stored, today: december).map(\.day) == ["2026-12-15"])
        #expect(schedule.nextDate(of: after, received: stored, today: december) == Fixture.day("2026-12-15"))
    }
}
