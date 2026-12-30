//
//  CarriedIncomeTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

struct CarriedIncomeTests {
    private let schedule = IncomeScheduleCalculator(calendar: Fixture.calendar)
    
    private func received(_ plan: IncomePlan, _ day: String, on receiptDay: String) -> Spend {
        Fixture.record(.income, 90_000, on: receiptDay, plan: plan, planDay: day, planAmount: plan.amount)
    }
    
    @Test func lastMonthsIncomeWaitsUntilTheNextOneOfTheSameSource() {
        let salary = Fixture.plan(first: "2026-01-30")
        
        #expect(schedule.expected(of: [salary], received: [], today: Fixture.day("2026-12-29")).map(\.day) == ["2026-11-30", "2026-12-30"])
        #expect(schedule.expected(of: [salary], received: [], today: Fixture.day("2026-12-30")).map(\.day) == ["2026-12-30"])
    }
    
    @Test func receiptRecordedThisMonthClosesLastMonthsDay() {
        let salary = Fixture.plan(first: "2026-01-30")
        let late = received(salary, "2026-11-30", on: "2026-12-01")
        let today = Fixture.day("2026-12-02")
        
        #expect(schedule.expected(of: [salary], received: [late], today: today).map(\.day) == ["2026-12-30"])
        #expect(schedule.history(of: salary, received: [late], today: today).first { $0.date == Fixture.day("2026-11-30") }?.status == .received)
    }
    
    @Test func weeklyIncomeCarriesOnlyItsLastDay() {
        let tips = Fixture.plan("Чаевые", amount: nil, cycle: .weekly, first: "2026-10-05")
        let expected = schedule.expected(of: [tips], received: [], today: Fixture.day("2026-11-01")).map(\.day)
        
        #expect(expected.first == "2026-10-26")
        #expect(!expected.contains("2026-10-19"))
    }
    
    @Test func olderUnmarkedDaysAreShownAsNotMarked() {
        let salary = Fixture.plan(first: "2026-08-05")
        let history = schedule.history(of: salary, received: [received(salary, "2026-09-05", on: "2026-09-05")], today: Fixture.day("2026-11-27"))
        
        #expect(history.map(\.status) == [.expected, .expected, .missed, .received, .missed])
        #expect(history.filter { $0.status == .missed }.map(\.date) == Fixture.days("2026-10-05", "2026-08-05"))
    }
    
    @Test func unmarkedIncomeStaysExpectedUntilTheNextOneArrives() {
        let salary = Fixture.plan(first: "2026-09-05")
        let receipts = [received(salary, "2026-09-05", on: "2026-09-05")]
        
        #expect(schedule.expected(of: [salary], received: receipts, today: Fixture.day("2026-11-03")).map(\.day) == ["2026-10-05", "2026-11-05"])
        #expect(schedule.expected(of: [salary], received: receipts, today: Fixture.day("2026-11-05")).map(\.day) == ["2026-11-05"])
    }
    
    @Test func quarterlyIncomeFromAnEarlierMonthIsStillExpected() {
        let rent = Fixture.plan("Аренда", amount: 30_000, cycle: .quarterly, first: "2026-09-15")
        
        #expect(schedule.expected(of: [rent], received: [], today: Fixture.day("2026-11-28")).map(\.day) == ["2026-09-15"])
    }
}
