//
//  EndDateTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

struct EndDateTests {
    private let recurrence = RecurrenceCalculator()
    private let policy = EndDatePolicy()
    
    @Test func loanFromTheScreenshotHasThirteenPaymentsEndingOnThe27th() {
        let loan = Fixture.payment(name: "Кредит", kind: .expense, amount: 20_000, first: "2026-11-27", last: "2027-11-28")
        let remaining = recurrence.remainingDueDates(for: loan, from: Fixture.day("2026-11-27"))
        
        #expect(remaining?.count == 13)
        #expect(recurrence.lastDueDate(for: loan) == Fixture.day("2027-11-27"))
    }
    
    @Test func defaultEndIsTheTwelfthMonthlyPayment() {
        let loan = Fixture.payment(kind: .expense, first: "2026-11-27")
        var withDefault = loan
        withDefault.lastBillDate = policy.defaultEnd(for: loan)
        
        #expect(withDefault.lastBillDate == Fixture.day("2027-10-27"))
        #expect(recurrence.remainingDueDates(for: withDefault, from: withDefault.firstBillDate)?.count == 12)
    }
    
    @Test(arguments: [
        (BillingCycle.monthly, "2026-01-31", "2026-12-31"),
        (.weekly, "2026-01-01", "2026-12-31"),
        (.quarterly, "2026-02-15", "2026-11-15"),
        (.semiannual, "2026-03-01", "2026-09-01"),
        (.yearly, "2026-03-01", "2026-03-01")
    ])
    func defaultEndStaysWithinOneYear(cycle: BillingCycle, first: String, expected: String) {
        let payment = Fixture.payment(cycle: cycle, first: first)
        
        #expect(policy.defaultEnd(for: payment) == Fixture.day(expected))
    }
    
    @Test func defaultEndIgnoresPausesAndAnOldEnd() {
        var payment = Fixture.payment(first: "2026-01-15", last: "2026-02-15")
        payment.pauses = [PausePeriod(start: Fixture.day("2026-11-01"))]
        
        #expect(policy.defaultEnd(for: payment) == Fixture.day("2026-12-15"))
    }
    
    @Test func endBeforeTheFirstPaymentIsReplacedWithTheDefault() {
        let payment = Fixture.payment(first: "2026-11-27", last: "2026-11-20")
        
        #expect(policy.end(for: payment, keepsChoice: true) == Fixture.day("2027-10-27"))
    }
    
    @Test func chosenValidEndIsKept() {
        let payment = Fixture.payment(first: "2026-11-27", last: "2027-03-01")
        
        #expect(policy.end(for: payment, keepsChoice: true) == Fixture.day("2027-03-01"))
        #expect(policy.end(for: Fixture.payment(first: "2026-11-27", last: "2026-11-27"), keepsChoice: true) == Fixture.day("2026-11-27"))
    }
    
    @Test func untouchedEndFollowsTheFirstPayment() {
        let payment = Fixture.payment(first: "2027-01-10", last: "2027-10-27")
        
        #expect(policy.end(for: payment, keepsChoice: false) == Fixture.day("2027-12-10"))
    }
    
    @Test func noEndStaysWithoutEnd() {
        #expect(policy.end(for: Fixture.payment(), keepsChoice: true) == nil)
        #expect(recurrence.lastDueDate(for: Fixture.payment()) == nil)
    }
}
