//
//  PaidTodayTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

struct PaidTodayTests {
    private let afternoon = Fixture.day("2026-03-10").addingTimeInterval(15 * 3600)
    
    private func bill(paidToday: Bool) -> Payment {
        var bill = Fixture.payment(name: "Электричество", kind: .expense, amount: 3_000, first: "2026-01-10")
        
        if paidToday {
            bill.setPaidAmount(3_200, on: Fixture.day("2026-03-10"))
        }
        
        return bill
    }
    
    private func due(_ payment: Payment, on day: String, paid: Bool) -> PaymentDue {
        PaymentDue(
            paymentID: payment.id,
            name: payment.name,
            amount: 3_000,
            currencyCode: "RUB",
            baseAmount: 3_000,
            day: day,
            isPaid: paid,
            colorHex: nil,
            iconValue: nil
        )
    }
    
    @Test func settledEndMovesToTomorrowOnlyWithAnAmountForToday() {
        #expect(bill(paidToday: false).settledEnd(today: afternoon) == Fixture.day("2026-03-10"))
        #expect(bill(paidToday: true).settledEnd(today: afternoon) == Fixture.day("2026-03-11"))
    }
    
    @MainActor
    @Test func paidTodayRowShowsTheNextCharge() {
        let factory = PaymentItemFactory()
        
        #expect(factory.item(for: bill(paidToday: false), today: afternoon).dueDate == Fixture.day("2026-03-10"))
        #expect(factory.item(for: bill(paidToday: true), today: afternoon).dueDate == Fixture.day("2026-04-10"))
    }
    
    @Test func widgetLeavesAPaymentPaidTodayOutOfWhatIsLeft() {
        let payment = bill(paidToday: true)
        let schedule = WidgetSchedule(
            today: afternoon,
            baseCode: "RUB",
            dues: [due(payment, on: "2026-03-10", paid: true), due(payment, on: "2026-03-25", paid: false)]
        )
        let left = Decimal(3_000)
        
        #expect(schedule.upcoming.map(\.day) == ["2026-03-25"])
        #expect(schedule.monthProgress.left.amount == left)
        #expect(schedule.monthProgress.paidCount == 1)
        #expect(schedule.monthProgress.totalCount == 2)
    }
    
    @Test func widgetSnapshotMarksOnlyPaidDays() {
        let payment = bill(paidToday: true)
        let source = WidgetSource(
            payments: [payment],
            isPremium: true,
            premiumUntil: nil,
            languageID: "ru",
            accentColor: .hamster,
            baseCode: "RUB",
            rates: nil,
            spends: nil,
            balance: nil
        )
        let dues = WidgetSnapshotBuilder().snapshot(of: source, now: afternoon).dues
        
        #expect(dues.first { $0.day == "2026-03-10" }?.isPaid == true)
        #expect(dues.first { $0.day == "2026-04-10" }?.isPaid == false)
    }
    
    @Test func historyTotalsOnlyPricedCharges() {
        var bill = Fixture.payment(kind: .expense, amount: nil, first: "2026-01-10")
        bill.setPaidAmount(3_000, on: Fixture.day("2026-02-10"))
        let history = PaymentHistoryCalculator().history(of: bill, today: afternoon)
        let total = Decimal(3_000)
        
        #expect(history.totalSpent == total)
    }
    
    @Test func paymentDueTodayCanBeMarkedAllDayLong() {
        let recurrence = RecurrenceCalculator(calendar: Fixture.calendar)
        let payment = Fixture.payment(first: "2026-10-28")
        let morning = Fixture.day("2026-11-28")
        let night = morning.addingTimeInterval(86_399)
        let fresh = Fixture.payment(first: "2026-11-28")
        
        #expect(recurrence.latestDueDate(for: payment, today: morning) == morning)
        #expect(recurrence.latestDueDate(for: payment, today: night) == morning)
        #expect(recurrence.latestDueDate(for: fresh, today: morning) == morning)
        #expect(recurrence.latestDueDate(for: Fixture.payment(first: "2026-11-29"), today: night) == nil)
    }
    
    @MainActor
    @Test func markedTodayMovesFromStillToPayToBilledWithTheTypedAmount() {
        let totals = TotalsCalculator(calendar: Fixture.calendar)
        var payment = Fixture.payment(amount: 100, first: "2026-10-28")
        let today = Fixture.day("2026-11-28").addingTimeInterval(3_600 * 15)
        let unmarkedLeft = totals.summary(of: [payment], mode: .stillToPay, period: .month, today: today, convert: Fixture.sameCurrency).amount
        let unmarkedBilled = totals.summary(of: [payment], mode: .billedSoFar, period: .month, today: today, convert: Fixture.sameCurrency).amount
        payment.setPaidAmount(120, on: Fixture.day("2026-11-28"))
        let left = totals.summary(of: [payment], mode: .stillToPay, period: .month, today: today, convert: Fixture.sameCurrency).amount
        let billed = totals.summary(of: [payment], mode: .billedSoFar, period: .month, today: today, convert: Fixture.sameCurrency).amount
        let price: Decimal = 100
        let paid: Decimal = 120
        let zero: Decimal = 0
        
        #expect(unmarkedLeft == price)
        #expect(unmarkedBilled == zero)
        #expect(left == zero)
        #expect(billed == paid)
    }
}
