//
//  PaymentActions.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class PaymentActions {
    var paymentToShow: Payment?
    var paymentToEdit: Payment?
    var paidPeriod: PaidPeriod?
    
    var editTitle: String {
        L10n("Payments.Menu.edit")
    }
    
    var markPaidTitle: String {
        L10n("PaidAmount.mark")
    }
    
    private(set) var toggledID: UUID?
    private(set) var toggleCount = 0
    
    let changes = ChangeRunner()
    let deletion = DeleteRequest<Payment>()
    
    private let store = PaymentStore.shared
    private let recurrence = RecurrenceCalculator()
    
    func activityTitle(for payment: Payment) -> String {
        payment.isArchived ? L10n("PaymentDetail.markActive") : L10n("PaymentDetail.markInactive")
    }
    
    func deleteMessage(for payment: Payment) -> String {
        String(format: L10n("Payments.Delete.message"), payment.name)
    }
    
    func toggleActivity(of payment: Payment) {
        var payment = store.payment(id: payment.id) ?? payment
        payment.togglePause(today: .now)
        
        if changes.run(.light, { try store.save(payment) }) {
            toggledID = payment.id
            toggleCount += 1
        }
    }
    
    func canMarkPaid(_ payment: Payment) -> Bool {
        recurrence.latestDueDate(for: payment, today: .now) != nil
    }
    
    func markPaid(_ payment: Payment, on date: Date? = nil) {
        guard let date = date ?? recurrence.latestDueDate(for: payment, today: .now) else { return }
        paidPeriod = PaidPeriod(payment: payment, date: date)
    }
    
    func save(_ payment: Payment) -> Bool {
        changes.run(.success) { try store.save(payment) }
    }
    
    func show(_ payment: Payment) {
        paymentToShow = payment
    }
    
    func edit(_ payment: Payment) {
        paymentToEdit = payment
    }
    
    func requestDelete(_ payment: Payment) {
        deletion.request(payment)
    }
    
    func delete(_ payment: Payment) {
        changes.run { try store.delete(payment) }
    }
    
    func reorder(_ ids: [UUID]) -> Bool {
        changes.run { try store.reorder(ids) }
    }
}
