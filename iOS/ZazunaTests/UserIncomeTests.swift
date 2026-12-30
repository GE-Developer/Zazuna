//
//  UserIncomeTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
struct UserIncomeTests {
    private let schedule = IncomeScheduleCalculator(calendar: Fixture.calendar)
    private let today = Usage.today
    
    private func expected(_ usage: Usage, today: Date = Usage.today) -> [ExpectedIncome] {
        schedule.expected(of: usage.plans.plans, received: usage.incomes.planned(), today: today)
    }
    
    private func receive(_ plan: IncomePlan, on day: String, in usage: Usage) throws {
        try usage.incomes.save(Fixture.record(.income, plan.amount ?? 0, on: day, plan: plan, planDay: day, planAmount: plan.amount))
    }
    
    @Test func receivingASalaryClosesTheExpectationAndCountsOnce() throws {
        let usage = try Usage()
        let salary = Fixture.plan("Зарплата", amount: 150_000, first: "2026-09-05")
        try usage.planService.save(salary)
        let expectation = try #require(expected(usage).first)
        
        #expect(expected(usage).map(\.date) == [Fixture.day("2026-11-05")])
        
        guard case .ready(let receipt) = usage.planService.outcome(for: expectation, today: today) else {
            Issue.record("Known amount should be received in one tap")
            return
        }
        
        try usage.planService.record(receipt)
        
        let reopened = try usage.reopened()
        let stored = try #require(reopened.incomes.allSpends().first)
        
        #expect(expected(reopened).isEmpty)
        #expect(reopened.incomes.allSpends().count == 1)
        #expect(stored.amount == 150_000)
        #expect(stored.planID == salary.id)
        #expect(stored.planDay == "2026-11-05")
        #expect(stored.note == "Зарплата")
        #expect(try #require(reopened.month("2026-11-15")).income.amount == 150_000)
    }
    
    @Test func variableIncomeAsksForTheAmountAndKeepsThePlanOpenEnded() throws {
        let usage = try Usage()
        let freelance = Fixture.plan("Фриланс", amount: nil, first: "2026-11-10")
        try usage.planService.save(freelance)
        let expectation = try #require(expected(usage).first)
        
        guard case .needsAmount(var draft) = usage.planService.outcome(for: expectation, today: today) else {
            Issue.record("Unknown amount should open the receipt form")
            return
        }
        
        draft.amount = 37_000
        try usage.planService.record(draft)
        
        let reopened = try usage.reopened()
        let plan = try #require(reopened.plans.plan(id: freelance.id))
        let history = schedule.history(of: plan, received: reopened.incomes.spends(ofPlan: plan.id), today: today)
        
        #expect(plan.amount == nil)
        #expect(expected(reopened).isEmpty)
        #expect(reopened.incomes.allSpends().map(\.amount) == [37_000])
        #expect(history.contains { $0.status == .received && $0.amount == 37_000 })
    }
    
    @Test func skippingAndRestoringAnExpectedIncome() throws {
        let usage = try Usage()
        let salary = Fixture.plan("Зарплата", amount: 150_000, first: "2026-09-05")
        try usage.planService.save(salary)
        let expectation = try #require(expected(usage).first)
        try usage.planService.skip(expectation)
        
        var reopened = try usage.reopened()
        let skipped = try #require(reopened.plans.plan(id: salary.id))
        
        #expect(expected(reopened).isEmpty)
        #expect(skipped.skippedDays == ["2026-11-05"])
        #expect(schedule.history(of: skipped, received: [], today: today).contains { $0.status == .skipped && $0.date == Fixture.day("2026-11-05") })
        
        try reopened.planService.restore(expectation)
        reopened = try reopened.reopened()
        
        #expect(expected(reopened).map(\.date) == [Fixture.day("2026-11-05")])
        #expect(try #require(reopened.plans.plan(id: salary.id)).skippedDays.isEmpty)
    }
    
    @Test func pauseHidesPaydaysInsideItAndResumeBringsTheNextOne() throws {
        let usage = try Usage()
        let salary = Fixture.plan("Зарплата", amount: 150_000, first: "2026-09-05")
        try usage.planService.save(salary)
        try receive(salary, on: "2026-09-05", in: usage)
        try usage.planService.togglePause(of: salary.id, today: Fixture.day("2026-10-01"))
        
        let paused = try #require(usage.plans.plan(id: salary.id))
        
        #expect(expected(usage).isEmpty)
        #expect(schedule.nextDate(of: paused, received: usage.incomes.planned(), today: today) == nil)
        #expect(TotalsCalculator(calendar: Fixture.calendar).summary(of: [paused], period: .month, today: today, convert: Usage.toBase).amount == 0)
        
        try usage.planService.togglePause(of: paused.id, today: today)
        
        let reopened = try usage.reopened()
        let plan = try #require(reopened.plans.plan(id: salary.id))
        
        #expect(!plan.isArchived)
        #expect(plan.pauses == [PausePeriod(start: Fixture.day("2026-10-01"), end: today)])
        #expect(expected(reopened).isEmpty)
        #expect(schedule.nextDate(of: plan, received: reopened.incomes.planned(), today: today) == Fixture.day("2026-12-05"))
        #expect(TotalsCalculator(calendar: Fixture.calendar).summary(of: [plan], period: .month, today: today, convert: Usage.toBase).amount == 150_000)
        #expect(reopened.incomes.allSpends().count == 1)
    }
    
    @Test func changingThePaydayMovesReceivedAndSkippedDaysWithIt() throws {
        let usage = try Usage()
        let salary = Fixture.plan("Зарплата", amount: 150_000, first: "2026-09-05", skipped: ["2026-09-05"])
        try usage.planService.save(salary)
        try receive(salary, on: "2026-10-05", in: usage)
        try receive(salary, on: "2026-11-05", in: usage)
        
        var edited = try #require(usage.plans.plan(id: salary.id))
        edited.firstDate = Fixture.day("2026-09-07")
        try usage.planService.save(edited)
        
        let reopened = try usage.reopened()
        let plan = try #require(reopened.plans.plan(id: salary.id))
        let received = reopened.incomes.spends(ofPlan: plan.id)
        let history = schedule.history(of: plan, received: received, today: today)
        
        #expect(plan.skippedDays == ["2026-09-07"])
        #expect(Set(received.compactMap(\.planDay)) == ["2026-10-07", "2026-11-07"])
        #expect(reopened.incomes.allSpends().count == 2)
        #expect(expected(reopened).isEmpty)
        #expect(!history.contains { $0.status == .missed })
        #expect(history.filter { $0.status == .received }.count == 2)
    }
    
    @Test func aLongerCycleStillExpectsTheNextIncome() throws {
        let usage = try Usage()
        let salary = Fixture.plan("Зарплата", amount: 150_000, first: "2026-09-05")
        try usage.planService.save(salary)
        for day in ["2026-09-05", "2026-10-05", "2026-11-05"] {
            try receive(salary, on: day, in: usage)
        }
        
        var edited = try #require(usage.plans.plan(id: salary.id))
        edited.cycle = .quarterly
        try usage.run(at: Fixture.moment("2026-11-20", 15)) { try usage.planService.save(edited) }
        
        let reopened = try usage.reopened()
        
        #expect(reopened.incomes.allSpends().compactMap(\.planDay) == ["2026-11-05", "2026-10-05", "2026-09-05"])
        #expect(expected(reopened, today: Fixture.day("2026-12-01")).map(\.day) == ["2026-12-05"])
    }
    
    @Test func movingThePaydayWithinAMonthStillCarriesAReceiptAFewDaysAhead() throws {
        let usage = try Usage()
        let salary = Fixture.plan("Зарплата", amount: 150_000, first: "2026-09-18")
        try usage.planService.save(salary)
        try receive(salary, on: "2026-11-18", in: usage)
        
        var edited = try #require(usage.plans.plan(id: salary.id))
        edited.firstDate = Fixture.day("2026-09-25")
        try usage.run(at: Fixture.moment("2026-11-20", 15)) { try usage.planService.save(edited) }
        
        #expect(try usage.reopened().incomes.allSpends().map(\.planDay) == ["2026-11-25"])
    }
    
    @Test func deletingAPlanKeepsTheReceivedAmountsAsTheDialogPromises() throws {
        let usage = try Usage()
        let salary = Fixture.plan("Зарплата", amount: 150_000, first: "2026-09-05")
        try usage.planService.save(salary)
        
        for day in ["2026-09-05", "2026-10-05", "2026-11-05"] {
            try receive(salary, on: day, in: usage)
        }
        
        try usage.planService.delete(salary)
        
        let reopened = try usage.reopened()
        let incomes = reopened.incomes.allSpends()
        
        #expect(reopened.plans.plans.isEmpty)
        #expect(incomes.count == 3)
        #expect(incomes.allSatisfy { $0.planID == nil && $0.amount == 150_000 })
        #expect(try #require(reopened.month("2026-10-15")).income.amount == 150_000)
        #expect(expected(reopened).isEmpty)
    }
    
    @Test func editingThePlanAmountLeavesReceivedIncomesAlone() throws {
        let usage = try Usage()
        let salary = Fixture.plan("Зарплата", amount: 150_000, first: "2026-09-05")
        try usage.planService.save(salary)
        try receive(salary, on: "2026-11-05", in: usage)
        
        var raised = try #require(usage.plans.plan(id: salary.id))
        raised.amount = 160_000
        try usage.planService.save(raised)
        
        let reopened = try usage.reopened()
        let plan = try #require(reopened.plans.plan(id: salary.id))
        let december = expected(reopened, today: Fixture.day("2026-12-01"))
        
        #expect(reopened.incomes.allSpends().map(\.amount) == [150_000])
        #expect(schedule.history(of: plan, received: reopened.incomes.spends(ofPlan: plan.id), today: today).contains { $0.status == .received && $0.amount == 150_000 })
        #expect(schedule.summary(of: december, baseCode: Usage.baseCode, convert: Usage.toBase).amount == 160_000)
        #expect(TotalsCalculator(calendar: Fixture.calendar).summary(of: [plan], period: .month, today: today, convert: Usage.toBase).amount == 160_000)
    }
    
    @Test func monthlyIncomeHeaderAddsUpDifferentCycles() throws {
        let usage = try Usage()
        try usage.planService.save(Fixture.plan("Зарплата", amount: 150_000, first: "2026-09-05", order: 0))
        try usage.planService.save(Fixture.plan("Аренда квартиры", amount: 30_000, cycle: .quarterly, first: "2026-10-01", order: 1))
        try usage.planService.save(Fixture.plan("Дивиденды", amount: 1_000, code: "USD", cycle: .yearly, first: "2026-06-15", order: 2))
        
        let reopened = try usage.reopened()
        let summary = TotalsCalculator(calendar: Fixture.calendar).summary(of: reopened.plans.plans, period: .month, today: today, convert: Usage.toBase)
        
        #expect(summary.amount == 167_500)
        #expect(summary.excludedCount == 0)
    }
}
