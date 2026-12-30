//
//  DueDayMoverTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

struct DueDayMoverTests {
    private let mover = DueDayMover(calendar: Fixture.calendar)
    
    @Test func paidAmountsFollowTheNewDayWithinOneCycle() {
        var bill = Fixture.payment(kind: .expense, amount: nil, first: "2026-01-10")
        let amounts: [String: Decimal] = ["2026-09-10": 100, "2026-10-10": 200, "2026-11-10": 300]
        bill.firstBillDate = Fixture.day("2026-01-12")
        
        #expect(mover.moved(amounts, in: bill) == ["2026-09-12": 100, "2026-10-12": 200, "2026-11-12": 300])
    }
    
    @Test func farMovesKeepTheOldDaysInsteadOfGluingThem() {
        var bill = Fixture.payment(kind: .expense, amount: nil, first: "2026-01-10")
        let amounts: [String: Decimal] = ["2026-08-10": 100, "2026-11-10": 300]
        bill.firstBillDate = Fixture.day("2026-11-25")
        
        #expect(mover.moved(amounts, in: bill) == ["2026-08-10": 100, "2026-11-25": 300])
    }
    
    @Test func twoAmountsLandingOnOneDayKeepTheNearest() {
        var bill = Fixture.payment(kind: .expense, amount: nil, first: "2026-01-10")
        let amounts: [String: Decimal] = ["2026-01-10": 100, "2026-02-10": 200]
        bill.cycle = .quarterly
        bill.firstBillDate = Fixture.day("2026-02-01")
        
        #expect(mover.moved(amounts, in: bill) == ["2026-02-01": 200, "2026-01-10": 100])
    }
    
    @Test func pausesDoNotBlockAMove() {
        var bill = Fixture.payment(kind: .expense, amount: nil, first: "2026-01-10")
        bill.pauses = [PausePeriod(start: Fixture.day("2026-03-01"))]
        bill.isArchived = true
        bill.firstBillDate = Fixture.day("2026-01-11")
        
        #expect(mover.day(nearestTo: "2026-03-10", in: bill) == "2026-03-11")
    }
    
    @Test func moveToTheEndOfTheMonthKeepsEveryPaidAmount() {
        let recurrence = RecurrenceCalculator(calendar: Fixture.calendar)
        var bill = Fixture.payment(kind: .expense, amount: 100, first: "2026-01-31")
        bill.paidAmounts = ["2026-02-28": 90, "2026-04-30": 95, "2026-05-31": 99]
        bill.firstBillDate = Fixture.day("2026-01-30")
        let moved = mover.moved(bill.paidAmounts, in: bill)
        let due = Set(recurrence.dueDates(for: bill, from: Fixture.day("2026-01-01"), until: Fixture.day("2026-07-01")).map(Fixture.calendar.dayString))
        let values: [Decimal] = [90, 95, 99]
        
        #expect(moved.count == 3)
        #expect(Set(moved.keys).isSubset(of: due))
        #expect(moved.values.sorted() == values)
    }
    
    @Test func weeklyToMonthlyKeepsTheNearestPaidWeekOnTheNewDay() {
        var payment = Fixture.payment(amount: 10, cycle: .weekly, first: "2026-11-02")
        payment.paidAmounts = ["2026-11-02": 11, "2026-11-09": 12, "2026-11-16": 13]
        payment.cycle = .monthly
        let moved = mover.moved(payment.paidAmounts, in: payment)
        let first: Decimal = 11
        
        #expect(moved["2026-11-02"] == first)
        #expect(moved.count == 3)
    }
    
    @Test func aPastMarkNeverPassesTheGivenToday() {
        var payment = Fixture.payment(amount: 20, first: "2026-01-15")
        payment.cycle = .yearly
        let today = Fixture.moment("2026-12-22", 15)
        let past: [String: Decimal] = ["2026-12-15": 17]
        let coming: [String: Decimal] = ["2026-12-23": 17]
        
        #expect(mover.moved(past, in: payment) == ["2027-01-15": 17])
        #expect(mover.moved(past, in: payment, notAfter: today) == past)
        #expect(mover.moved(coming, in: payment, notAfter: today) == ["2027-01-15": 17])
    }
    
    @Test func aPastMarkMayLandOnTodayItself() {
        var payment = Fixture.payment(amount: 20, first: "2026-01-15")
        payment.cycle = .yearly
        payment.firstBillDate = Fixture.day("2026-12-22")
        
        #expect(mover.day(nearestTo: "2026-12-15", in: payment, notAfter: Fixture.moment("2026-12-22", 15)) == "2026-12-22")
        #expect(mover.day(nearestTo: "2026-12-15", in: payment, notAfter: Fixture.moment("2026-12-21", 15)) == "2026-12-15")
    }
}
