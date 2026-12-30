//
//  PaymentActions.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class PaymentActions: DeletionActions {
    var paymentToShow: Payment?
    var paymentToEdit: Payment?
    var paidPeriod: PaidPeriod?
    
    var markPaidTitle: String {
        L10n("PaidAmount.mark")
    }
    
    private(set) var toggledID: UUID?
    private(set) var toggleCount = 0
    
    let changes: ChangeRunner
    let deletion = DeleteRequest<Payment>()
    let titles = CommonTitles()
    
    private let store = PaymentStore.shared
    private let recurrence = RecurrenceCalculator()
    private let keeper = BalanceKeeper()
    
    init(changes: ChangeRunner = ChangeRunner()) {
        self.changes = changes
    }
    
    func deleteMessage(for payment: Payment) -> String {
        String(format: L10n("Payments.Delete.message"), payment.name)
    }
    
    @discardableResult
    func toggleActivity(of payment: Payment) -> Bool {
        guard changes.run(.light, { try togglePause(of: payment.id, today: AppDependencies.now) }) else { return false }
        
        toggledID = payment.id
        toggleCount += 1
        return true
    }
    
    func togglePause(of id: UUID, today: Date) throws {
        guard var payment = store.payment(id: id) else { return }
        
        payment.togglePause(today: today, from: recurrence.pauseStart(for: payment, today: today))
        try store.save(payment)
    }
    
    func canMarkPaid(_ payment: Payment) -> Bool {
        recurrence.latestDueDate(for: payment, today: AppDependencies.now) != nil
    }
    
    func markPaid(_ payment: Payment, on date: Date? = nil) {
        guard let date = date ?? recurrence.latestDueDate(for: payment, today: AppDependencies.now) else { return }
        paidPeriod = PaidPeriod(payment: payment, date: date)
    }
    
    func save(_ payment: Payment) -> Bool {
        var payment = payment
        
        if payment.importDay != nil, store.payment(id: payment.id) == nil {
            payment.importDay = Calendar.zazuna.dayString(from: AppDependencies.now)
        }
        
        return changes.run(.success) { try store.save(payment) }
    }
    
    func show(_ payment: Payment) {
        paymentToShow = payment
    }
    
    func edit(_ payment: Payment) {
        paymentToEdit = payment
    }
    
    @discardableResult
    func delete(_ payment: Payment) -> Bool {
        changes.run { try keeper.delete(payment, now: AppDependencies.now) }
    }
    
    func reorder(_ ids: [UUID]) -> Bool {
        changes.run { try store.reorder(ids) }
    }
}
