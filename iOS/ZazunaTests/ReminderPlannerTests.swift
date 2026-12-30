//
//  ReminderPlannerTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

struct ReminderPlannerTests {
    private let planner = ReminderPlanner()
    
    private func payment(_ name: String = "Netflix", cycle: BillingCycle = .monthly, first: String = "2026-03-15", last: String? = nil, reminder: ReminderOffset) -> Payment {
        var payment = Fixture.payment(name: name, cycle: cycle, first: first, last: last)
        payment.reminder = reminder
        return payment
    }
    
    @Test func offsetsFireAtNineBeforeTheDueDay() {
        let now = Fixture.moment("2026-03-01", 12)
        
        for (offset, day) in [(ReminderOffset.sameDay, "2026-03-15"), (.oneDay, "2026-03-14"), (.threeDays, "2026-03-12"), (.oneWeek, "2026-03-08")] {
            let first = planner.reminders(for: [payment(reminder: offset)], now: now).first
            #expect(first?.fireDate == Fixture.moment(day, 9))
            #expect(first?.dueDate == Fixture.day("2026-03-15"))
        }
    }
    
    @Test func reminderInThePastIsSkippedForTheNextCharge() {
        let late = planner.reminders(for: [payment(reminder: .sameDay)], now: Fixture.moment("2026-03-15", 10)).first
        let early = planner.reminders(for: [payment(reminder: .sameDay)], now: Fixture.moment("2026-03-15", 8)).first
        
        #expect(late?.dueDate == Fixture.day("2026-04-15"))
        #expect(early?.fireDate == Fixture.moment("2026-03-15", 9))
        #expect(early?.isOnDueDay == true)
    }
    
    @Test func pausedNoneAndFinishedPaymentsGetNoReminders() {
        var paused = payment(reminder: .oneDay)
        paused.togglePause(today: Fixture.day("2026-03-01"))
        let finished = payment(first: "2025-01-15", last: "2026-02-15", reminder: .oneDay)
        let silent = payment(reminder: .none)
        
        #expect(planner.reminders(for: [paused, finished, silent], now: Fixture.moment("2026-03-01", 12)).isEmpty)
    }
    
    @Test func resumedPaymentGetsRemindersAgain() {
        var payment = payment(reminder: .oneDay)
        payment.togglePause(today: Fixture.day("2026-02-01"))
        payment.togglePause(today: Fixture.day("2026-03-01"))
        
        #expect(planner.reminders(for: [payment], now: Fixture.moment("2026-03-01", 12)).first?.dueDate == Fixture.day("2026-03-15"))
    }
    
    @Test func lastBillDateEndsTheReminders() {
        let loan = payment(first: "2026-03-15", last: "2026-05-15", reminder: .oneDay)
        
        #expect(planner.reminders(for: [loan], now: Fixture.moment("2026-03-01", 12)).map(\.dueDate) == Fixture.days("2026-03-15", "2026-04-15", "2026-05-15"))
    }
    
    @Test func atMostSixtyEarliestRemindersAreKeptAcrossPayments() {
        let daily = payment("Daily", cycle: .daily, first: "2026-03-02", reminder: .sameDay)
        let monthly = payment("Monthly", first: "2026-03-20", reminder: .oneWeek)
        let reminders = planner.reminders(for: [daily, monthly], now: Fixture.moment("2026-03-01", 12))
        
        #expect(reminders.count == 60)
        #expect(reminders.map(\.fireDate) == reminders.map(\.fireDate).sorted())
        #expect(reminders.contains { $0.payment.name == "Monthly" && $0.dueDate == Fixture.day("2026-03-20") })
        #expect(Set(reminders.map(\.id)).count == 60)
    }
    
    @Test func premiumEndCutsReminders() {
        let reminders = planner.reminders(for: [payment(reminder: .oneDay)], now: Fixture.moment("2026-03-01", 12), until: Fixture.day("2026-05-01"))
        
        #expect(reminders.map(\.dueDate) == Fixture.days("2026-03-15", "2026-04-15"))
    }
}
