//
//  PaymentDetailTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
struct PaymentDetailTests {
    private var money: MoneyFormatter {
        Formatters.current.money
    }
    
    private var days: DayFormatter {
        Formatters.current.day
    }
    
    @Test func theLatestBillIsMarkedAndNothingBeforeTheFirstOne() throws {
        let usage = try Usage.premium()
        var paused = Fixture.payment(name: "Кино", first: "2026-09-05")
        paused.isArchived = true
        paused.pauses = [PausePeriod(start: Fixture.day("2026-11-01"))]
        try usage.payments.save(paused)
        let netflix = try usage.payment("Netflix", 799, first: "2026-10-05")
        let today = try usage.payment("Аренда", 45_000, kind: .expense, first: "2026-10-28")
        let future = try usage.payment("Курс", 300, first: "2026-12-05")
        
        usage.run {
            let screens = [netflix, today, paused, future].map { PaymentDetailViewModel(payment: $0) }
            screens.forEach { $0.markLatestPaid() }
            
            #expect(screens.map { $0.actions.paidPeriod?.date } == [Fixture.day("2026-11-05"), Usage.today, Fixture.day("2026-10-05"), nil])
            #expect(screens.map(\.canMarkPaid) == [true, true, true, false])
        }
    }
    
    @Test func aHistoryRowIsMarkedUnlessItsDayIsAhead() throws {
        let usage = try Usage()
        let netflix = try usage.payment("Netflix", 799, first: "2026-10-05")
        let rent = try usage.payment("Аренда", 45_000, kind: .expense, first: "2026-10-28")
        
        usage.run {
            #expect(markedDays(of: netflix) == [nil, Fixture.day("2026-11-05"), Fixture.day("2026-10-05")])
            #expect(markedDays(of: rent) == [Usage.today, Fixture.day("2026-10-28")])
        }
    }
    
    @Test func aMarkForTodayShowsThePaidSumAndTheNextBill() throws {
        let usage = try Usage()
        let rent = try usage.payment("Аренда", 45_000, kind: .expense, first: "2026-10-28")
        let screen = usage.run { PaymentDetailViewModel(payment: rent) }
        
        #expect(screen.paidMoney == nil)
        #expect(screen.nextDateText == days.string(Usage.today))
        
        try usage.payments.setPaidAmount(46_500, on: Usage.today, of: rent.id)
        
        #expect(screen.paidMoney == money.strings(46_500, code: "RUB"))
        #expect(screen.nextDateText == days.string(Fixture.day("2026-12-28")))
        #expect(screen.amount == money.strings(45_000, code: "RUB"))
    }
    
    @Test func theRestOfAnEndingPaymentIsCountedUntilItIsPaused() throws {
        let usage = try Usage()
        var course = try usage.payment("Курс", 300, first: "2026-10-05", last: "2027-02-05")
        let netflix = try usage.payment("Netflix", 799, first: "2026-10-05")
        let screen = usage.run { PaymentDetailViewModel(payment: course) }
        
        #expect(screen.remaining == money.strings(900, code: "RUB"))
        #expect(usage.run { PaymentDetailViewModel(payment: netflix).remaining } == nil)
        
        course.isArchived = true
        try usage.payments.save(course)
        
        #expect(screen.remaining == nil)
        #expect(screen.nextDateText == nil)
    }
    
    @Test func theOpenScreenFollowsTheDayAndTheStore() throws {
        let usage = try Usage()
        let netflix = try usage.payment("Netflix", 799, first: "2026-11-29")
        let screen = usage.run { PaymentDetailViewModel(payment: netflix) }
        
        #expect(!screen.canMarkPaid)
        
        usage.run(at: Fixture.moment("2026-11-29", 0.5)) { screen.refreshToday() }
        
        #expect(screen.canMarkPaid)
        #expect(!screen.isDeleted)
        
        try usage.payments.delete(netflix)
        
        #expect(screen.isDeleted)
        #expect(screen.payment.name == "Netflix")
    }
    
    @Test func aReminderIsMutedOnlyWhenItWouldOtherwiseCome() throws {
        let usage = try Usage()
        var netflix = Fixture.payment(first: "2026-10-05")
        netflix.reminder = .oneDay
        try usage.payments.save(netflix)
        let screen = usage.run { PaymentDetailViewModel(payment: netflix) }
        screen.isNotificationsOff = true
        
        #expect(!screen.isReminderMuted)
        #expect(screen.reminderText == L10n("PaymentDetail.reminder.locked"))
        
        usage.purchases.testTier = .premium
        
        #expect(screen.isReminderMuted)
        #expect(screen.reminderText == L10n("PaymentDetail.reminder.off"))
        
        screen.isNotificationsOff = false
        
        #expect(!screen.isReminderMuted)
        #expect(screen.reminderText == netflix.reminder.title)
    }
    
    // MARK: - Helpers
    
    private func markedDays(of payment: Payment) -> [Date?] {
        let screen = PaymentDetailViewModel(payment: payment)
        return screen.history.entries.map { entry in
            screen.actions.paidPeriod = nil
            screen.markPaid(entry)
            return screen.actions.paidPeriod?.date
        }
    }
}
