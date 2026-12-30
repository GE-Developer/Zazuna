//
//  PaceCalculatorTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

struct PaceCalculatorTests {
    private let calculator = PaceCalculator(calendar: Fixture.calendar)
    private let today = Fixture.moment("2026-12-15", 15)
    
    @Test(arguments: [(1_000, 500, 2), (1_001, 500, 3), (500, 500, 1), (1, 500, 1)] as [(Decimal, Decimal, Int)])
    func lastPartOfTheSumTakesAWholeMonth(left: Decimal, perMonth: Decimal, months: Int) {
        #expect(calculator.months(left: left, perMonth: perMonth) == months)
    }
    
    @Test func sumConvertedWithATailDoesNotAddAMonth() {
        let perMonth = Decimal(100) / 3
        
        #expect(Decimal(100) / perMonth > 3)
        #expect(calculator.months(left: 100, perMonth: perMonth) == 3)
    }
    
    @Test func nothingLeftOrNothingPutAsideHasNoPace() {
        #expect(calculator.months(left: 0, perMonth: 500) == nil)
        #expect(calculator.months(left: 1_000, perMonth: 0) == nil)
        #expect(calculator.months(left: 1_000, perMonth: -5) == nil)
        #expect(calculator.need(left: 0, until: Fixture.day("2027-05-01"), today: today) == nil)
    }
    
    @Test func monthsRunOnAcrossTheNewYear() {
        #expect(calculator.month(after: 1, from: today) == Fixture.day("2027-01-01"))
        #expect(calculator.month(after: 14, from: today) == Fixture.day("2028-02-01"))
    }
    
    @Test func hopelessPaceNamesTheMonthsWithoutADate() {
        #expect(calculator.months(left: 150_000, perMonth: 1) == 150_000)
        #expect(calculator.month(after: 150_000, from: today) == nil)
    }
    
    @Test func needSpreadsTheRestAsGoalsAndDebtsDo() {
        let deadline = Fixture.day("2027-05-20")
        let goal = Goal(currencyCode: "RUB", target: 120_000, deadline: deadline)
        let debt = Debt(amount: 120_000, currencyCode: "RUB", dueDate: deadline)
        let need = calculator.need(left: 60_000, until: deadline, today: today)
        
        #expect(need == 12_000)
        #expect(need == GoalCalculator(calendar: Fixture.calendar).monthlyNeed(of: goal, saved: 60_000, today: today))
        #expect(need == DebtCalculator(calendar: Fixture.calendar).monthlyNeed(of: debt, repaid: 60_000, today: today))
    }
    
    @Test func needEndsWithTheAskedDay() {
        #expect(calculator.need(left: 900, until: Fixture.day("2026-12-15"), today: today) == 900)
        #expect(calculator.need(left: 900, until: Fixture.day("2026-12-14"), today: today) == nil)
    }
    
    @Test func needAndMonthsAreTheSamePace() throws {
        let need = try #require(calculator.need(left: 1_000, until: Fixture.day("2027-03-31"), today: today))
        let months = try #require(calculator.months(left: 1_000, perMonth: need))
        
        #expect(months == 3)
        #expect(calculator.month(after: months, from: today) == Fixture.day("2027-03-01"))
    }
}
