//
//  RecurrenceCalculatorTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

struct RecurrenceCalculatorTests {
    private let calculator = RecurrenceCalculator()
    
    private func dates(_ payment: Payment, _ from: String, _ until: String) -> [Date] {
        calculator.dueDates(for: payment, from: Fixture.day(from), until: Fixture.day(until))
    }
    
    @Test func monthlyKeepsTheDayOfMonthWithoutDrift() {
        let payment = Fixture.payment(first: "2026-01-31")
        let dates = calculator.dueDates(for: payment, from: Fixture.day("2026-01-01"), until: Fixture.day("2026-06-01"))
        
        #expect(dates == Fixture.days("2026-01-31", "2026-02-28", "2026-03-31", "2026-04-30", "2026-05-31"))
    }
    
    @Test func nextDueDateCountsTodayAsDue() {
        let payment = Fixture.payment(first: "2026-01-15")
        
        #expect(calculator.nextDueDate(for: payment, from: Fixture.day("2026-03-15")) == Fixture.day("2026-03-15"))
        #expect(calculator.nextDueDate(for: payment, from: Fixture.day("2026-03-16")) == Fixture.day("2026-04-15"))
    }
    
    @Test func nextDueDateBeforeTheFirstBillIsTheFirstBill() {
        let payment = Fixture.payment(first: "2026-01-15")
        
        #expect(calculator.nextDueDate(for: payment, from: Fixture.day("2025-11-02")) == Fixture.day("2026-01-15"))
    }
    
    @Test func lastBillDateIsInclusive() {
        let payment = Fixture.payment(first: "2026-01-15", last: "2026-03-15")
        let dates = calculator.dueDates(for: payment, from: Fixture.day("2026-01-01"), until: Fixture.day("2027-01-01"))
        
        #expect(dates == Fixture.days("2026-01-15", "2026-02-15", "2026-03-15"))
        #expect(calculator.nextDueDate(for: payment, from: Fixture.day("2026-03-16")) == nil)
    }
    
    @Test func pausedDatesAreSkipped() {
        var payment = Fixture.payment(first: "2026-01-15")
        payment.pauses = [PausePeriod(start: Fixture.day("2026-02-01"), end: Fixture.day("2026-03-01"))]
        let dates = calculator.dueDates(for: payment, from: Fixture.day("2026-01-01"), until: Fixture.day("2026-05-01"))
        
        #expect(dates == Fixture.days("2026-01-15", "2026-03-15", "2026-04-15"))
    }
    
    @Test func openPauseSkipsEverythingAfterItsStart() {
        var payment = Fixture.payment(first: "2026-01-15")
        payment.pauses = [PausePeriod(start: Fixture.day("2026-02-20"))]
        let dates = calculator.dueDates(for: payment, from: Fixture.day("2026-01-01"), until: Fixture.day("2026-06-01"))
        
        #expect(dates == Fixture.days("2026-01-15", "2026-02-15"))
    }
    
    @Test(arguments: [
        (BillingCycle.daily, "2026-02-01", 31),
        (.weekly, "2026-02-01", 5),
        (.biweekly, "2026-02-01", 3),
        (.monthly, "2027-01-01", 12),
        (.quarterly, "2027-01-01", 4),
        (.semiannual, "2027-01-01", 2),
        (.yearly, "2028-01-01", 2)
    ])
    func cycleStep(cycle: BillingCycle, until: String, count: Int) {
        let payment = Fixture.payment(cycle: cycle, first: "2026-01-01")
        let dates = calculator.dueDates(for: payment, from: Fixture.day("2026-01-01"), until: Fixture.day(until))
        
        #expect(dates.count == count)
        #expect(dates.first == Fixture.day("2026-01-01"))
    }
    
    @Test func yearlyLeapDayFallsBackToFebruary28() {
        let payment = Fixture.payment(cycle: .yearly, first: "2024-02-29")
        let dates = calculator.dueDates(for: payment, from: Fixture.day("2025-01-01"), until: Fixture.day("2029-01-01"))
        
        #expect(dates == Fixture.days("2025-02-28", "2026-02-28", "2027-02-28", "2028-02-29"))
    }
    
    @Test func intervalEndIsExclusive() {
        let payment = Fixture.payment(first: "2026-01-15")
        let dates = calculator.dueDates(for: payment, from: Fixture.day("2026-02-15"), until: Fixture.day("2026-03-15"))
        
        #expect(dates == Fixture.days("2026-02-15"))
    }
    
    @Test func upcomingDueDatesStopAtTheLastBill() {
        let payment = Fixture.payment(first: "2026-01-15", last: "2026-04-15")
        
        #expect(calculator.upcomingDueDates(for: payment, from: Fixture.day("2026-01-20"), count: 5) == Fixture.days("2026-02-15", "2026-03-15", "2026-04-15"))
    }
    
    @Test func remainingDueDatesNeedALastBill() {
        let open = Fixture.payment(first: "2026-01-15")
        let ending = Fixture.payment(first: "2026-01-15", last: "2026-04-15")
        
        #expect(calculator.remainingDueDates(for: open, from: Fixture.day("2026-02-01")) == nil)
        #expect(calculator.remainingDueDates(for: ending, from: Fixture.day("2026-02-01")) == Fixture.days("2026-02-15", "2026-03-15", "2026-04-15"))
    }
    
    @Test func monthlyFromThe30thClampsInFebruaryAndComesBack() {
        let payment = Fixture.payment(first: "2026-01-30")
        
        #expect(dates(payment, "2026-01-01", "2026-05-01") == Fixture.days("2026-01-30", "2026-02-28", "2026-03-30", "2026-04-30"))
    }
    
    @Test func monthlyFromThe31stUsesFebruary29InALeapYear() {
        let payment = Fixture.payment(first: "2028-01-31")
        
        #expect(dates(payment, "2028-01-01", "2028-05-01") == Fixture.days("2028-01-31", "2028-02-29", "2028-03-31", "2028-04-30"))
    }
    
    @Test func monthlyFromThe29thInAShortFebruary() {
        let payment = Fixture.payment(first: "2027-01-29")
        
        #expect(dates(payment, "2027-01-01", "2027-04-01") == Fixture.days("2027-01-29", "2027-02-28", "2027-03-29"))
    }
    
    @Test func quarterlyAndHalfYearlyFromTheMonthEndCrossTheYear() {
        let quarterly = Fixture.payment(cycle: .quarterly, first: "2026-11-30")
        let halfYearly = Fixture.payment(cycle: .semiannual, first: "2026-08-31")
        
        #expect(dates(quarterly, "2026-11-01", "2027-12-01") == Fixture.days("2026-11-30", "2027-02-28", "2027-05-30", "2027-08-30", "2027-11-30"))
        #expect(dates(halfYearly, "2026-08-01", "2028-03-01") == Fixture.days("2026-08-31", "2027-02-28", "2027-08-31", "2028-02-29"))
    }
    
    @Test func weeklyAndBiweeklyCrossTheNewYear() {
        let weekly = Fixture.payment(cycle: .weekly, first: "2026-12-28")
        let biweekly = Fixture.payment(cycle: .biweekly, first: "2026-12-21")
        
        #expect(dates(weekly, "2026-12-27", "2027-01-12") == Fixture.days("2026-12-28", "2027-01-04", "2027-01-11"))
        #expect(dates(biweekly, "2026-12-27", "2027-02-01") == Fixture.days("2027-01-04", "2027-01-18"))
    }
    
    @Test func nextDueDateAroundAClampedFebruary() {
        let payment = Fixture.payment(first: "2026-01-31")
        
        #expect(calculator.nextDueDate(for: payment, from: Fixture.day("2026-02-28")) == Fixture.day("2026-02-28"))
        #expect(calculator.nextDueDate(for: payment, from: Fixture.day("2026-03-01")) == Fixture.day("2026-03-31"))
        #expect(calculator.nextDueDate(for: payment, from: Fixture.day("2026-12-31").addingTimeInterval(23 * 3600)) == Fixture.day("2026-12-31"))
        #expect(calculator.nextDueDate(for: payment, from: Fixture.day("2027-01-01")) == Fixture.day("2027-01-31"))
    }
    
    @Test func yearlyLeapDayNextDueDate() {
        let payment = Fixture.payment(cycle: .yearly, first: "2028-02-29")
        
        #expect(calculator.nextDueDate(for: payment, from: Fixture.day("2029-03-01")) == Fixture.day("2030-02-28"))
        #expect(calculator.nextDueDate(for: payment, from: Fixture.day("2032-02-01")) == Fixture.day("2032-02-29"))
    }
    
    @Test(arguments: ["Asia/Tbilisi", "America/Santiago", "Pacific/Apia"])
    func nextDueDatesMatchABruteForceSchedule(zone: String) throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: zone))
        let recurrence = RecurrenceCalculator(calendar: calendar)
        let end = try #require(calendar.date(fromDay: "2012-03-01"))
        var mismatches: [String] = []
        
        for first in ["2011-01-31", "2011-08-31", "2011-12-29", "2008-02-29"] {
            for cycle in BillingCycle.allCases {
                let anchor = try #require(calendar.date(fromDay: first))
                let payment = Payment(name: "x", amount: 1, currencyCode: "RUB", cycle: cycle, firstBillDate: anchor)
                var schedule: [Date] = []
                while schedule.last.map({ $0 <= end }) ?? true {
                    schedule.append(try #require(calendar.date(byAdding: cycle.component, value: schedule.count * cycle.step, to: anchor)))
                }
                var day = try #require(calendar.date(fromDay: "2011-01-01"))
                var index = 0
                
                while day < end {
                    while schedule[index] < calendar.startOfDay(for: day) { index += 1 }
                    let found = recurrence.nextDueDate(for: payment, from: day.addingTimeInterval(13 * 3600))
                    if found != schedule[index] { mismatches.append("\(first) \(cycle) \(calendar.dayString(from: day))") }
                    day = try #require(calendar.date(byAdding: .day, value: 1, to: day))
                }
            }
        }
        
        #expect(mismatches.isEmpty)
    }
    
    @Test func pauseOnTheDueDaySkipsItAndResumingTheSameDayBringsItBack() {
        var payment = Fixture.payment(first: "2026-01-15")
        let dueDay = Fixture.day("2026-03-15").addingTimeInterval(10 * 3600)
        payment.togglePause(today: dueDay)
        
        #expect(!dates(payment, "2026-03-01", "2026-06-01").contains(Fixture.day("2026-03-15")))
        
        payment.togglePause(today: dueDay)
        
        #expect(dates(payment, "2026-03-01", "2026-06-01") == Fixture.days("2026-03-15", "2026-04-15", "2026-05-15"))
    }
    
    @Test func pauseFromTheNextDayKeepsTheDueDayAndResumingBeforeItStartsRemovesIt() {
        var payment = Fixture.payment(first: "2026-01-15")
        payment.pauses = [PausePeriod(start: Fixture.day("2026-02-01"), end: Fixture.day("2026-02-10"))]
        let earlier = payment.pauses
        let dueDay = Fixture.day("2026-03-15").addingTimeInterval(10 * 3600)
        payment.togglePause(today: dueDay, from: Fixture.day("2026-03-16"))
        
        #expect(payment.isArchived)
        #expect(payment.pauses == earlier + [PausePeriod(start: Fixture.day("2026-03-16"))])
        #expect(dates(payment, "2026-03-01", "2026-06-01") == Fixture.days("2026-03-15"))
        #expect(calculator.latestDueDate(for: payment, today: dueDay) == Fixture.day("2026-03-15"))
        
        payment.togglePause(today: dueDay.addingTimeInterval(3600))
        
        #expect(!payment.isArchived)
        #expect(payment.pauses == earlier)
        #expect(dates(payment, "2026-03-01", "2026-06-01") == Fixture.days("2026-03-15", "2026-04-15", "2026-05-15"))
    }
    
    @Test func resumingOnTheDayAPauseStartsClosesItThere() {
        var payment = Fixture.payment(first: "2026-01-15")
        payment.togglePause(today: Fixture.day("2026-03-15").addingTimeInterval(22 * 3600), from: Fixture.day("2026-03-16"))
        payment.togglePause(today: Fixture.day("2026-03-16").addingTimeInterval(3600))
        
        #expect(!payment.isArchived)
        #expect(payment.pauses == [PausePeriod(start: Fixture.day("2026-03-16"), end: Fixture.day("2026-03-16"))])
        #expect(dates(payment, "2026-03-01", "2026-06-01") == Fixture.days("2026-03-15", "2026-04-15", "2026-05-15"))
    }
    
    @Test func pauseStartsTheNextDayOnlyWhenTodayIsADueDay() {
        let today = Fixture.day("2026-03-15").addingTimeInterval(15 * 3600)
        let tomorrow = Fixture.day("2026-03-16")
        var pausedBefore = Fixture.payment(first: "2026-01-15")
        pausedBefore.pauses = [PausePeriod(start: Fixture.day("2026-02-01"), end: Fixture.day("2026-02-10"))]
        
        #expect(calculator.pauseStart(for: Fixture.payment(first: "2026-01-15"), today: today) == tomorrow)
        #expect(calculator.pauseStart(for: Fixture.payment(first: "2026-01-14"), today: today) == nil)
        #expect(calculator.pauseStart(for: Fixture.payment(first: "2026-03-15"), today: today) == tomorrow)
        #expect(calculator.pauseStart(for: Fixture.payment(first: "2026-03-16"), today: today) == nil)
        #expect(calculator.pauseStart(for: Fixture.payment(first: "2025-12-15", last: "2026-02-15"), today: today) == nil)
        #expect(calculator.pauseStart(for: Fixture.payment(first: "2026-01-15", last: "2026-03-15"), today: today) == tomorrow)
        #expect(calculator.pauseStart(for: Fixture.payment(cycle: .daily, first: "2026-03-01"), today: today) == tomorrow)
        #expect(calculator.pauseStart(for: Fixture.payment(cycle: .weekly, first: "2026-03-01"), today: today) == tomorrow)
        #expect(calculator.pauseStart(for: Fixture.payment(cycle: .weekly, first: "2026-03-02"), today: today) == nil)
        #expect(calculator.pauseStart(for: pausedBefore, today: today) == tomorrow)
    }
    
    @Test func pauseWithThePauseStartKeepsTheDueDayAndStartsTodayOnOtherDays() {
        var payment = Fixture.payment(first: "2026-01-15")
        payment.pauses = [PausePeriod(start: Fixture.day("2026-02-01"), end: Fixture.day("2026-02-10"))]
        let earlier = payment.pauses
        let dueDay = Fixture.day("2026-03-15").addingTimeInterval(15 * 3600)
        payment.togglePause(today: dueDay, from: calculator.pauseStart(for: payment, today: dueDay))
        
        #expect(payment.pauses == earlier + [PausePeriod(start: Fixture.day("2026-03-16"))])
        #expect(dates(payment, "2026-03-01", "2026-06-01") == Fixture.days("2026-03-15"))
        #expect(calculator.latestDueDate(for: payment, today: dueDay) == Fixture.day("2026-03-15"))
        
        var other = Fixture.payment(first: "2026-01-15")
        let dayBefore = Fixture.day("2026-03-14").addingTimeInterval(15 * 3600)
        other.togglePause(today: dayBefore, from: calculator.pauseStart(for: other, today: dayBefore))
        
        #expect(other.pauses == [PausePeriod(start: Fixture.day("2026-03-14"))])
        #expect(dates(other, "2026-03-01", "2026-06-01").isEmpty)
    }
    
    @Test func pauseBeforeTheFirstPaymentSkipsItUntilResumed() {
        var payment = Fixture.payment(first: "2026-12-10")
        payment.togglePause(today: Fixture.day("2026-11-27"))
        
        #expect(calculator.dueDates(for: payment, from: Fixture.day("2026-11-01"), until: Fixture.day("2027-06-01")).isEmpty)
        
        payment.togglePause(today: Fixture.day("2027-01-05"))
        
        #expect(dates(payment, "2026-11-01", "2027-04-01") == Fixture.days("2027-01-10", "2027-02-10", "2027-03-10"))
    }
    
    @Test func severalPausesSkipOnlyTheirOwnDays() {
        var payment = Fixture.payment(cycle: .weekly, first: "2026-03-02")
        payment.togglePause(today: Fixture.day("2026-03-09"))
        payment.togglePause(today: Fixture.day("2026-03-10"))
        payment.togglePause(today: Fixture.day("2026-03-23"))
        payment.togglePause(today: Fixture.day("2026-04-01"))
        
        #expect(payment.pauses.count == 2)
        #expect(!payment.isArchived)
        #expect(dates(payment, "2026-03-01", "2026-04-14") == Fixture.days("2026-03-02", "2026-03-16", "2026-04-06", "2026-04-13"))
    }
    
    @Test func pausesDoNotMoveTheEndOfAPaymentWithAnEndDate() {
        var loan = Fixture.payment(kind: .expense, first: "2026-01-10", last: "2026-06-10")
        loan.pauses = [PausePeriod(start: Fixture.day("2026-02-01"), end: Fixture.day("2026-04-01"))]
        
        #expect(calculator.remainingDueDates(for: loan, from: loan.firstBillDate) == Fixture.days("2026-01-10", "2026-04-10", "2026-05-10", "2026-06-10"))
        #expect(calculator.nextDueDate(for: loan, from: Fixture.day("2026-06-11")) == nil)
    }
}
