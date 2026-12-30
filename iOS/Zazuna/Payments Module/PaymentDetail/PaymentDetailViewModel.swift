//
//  PaymentDetailViewModel.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class PaymentDetailViewModel {
    var isHistoryExpanded = true
    var isNotificationsOff = false
    
    var payment: Payment {
        store.payment(id: initialPayment.id) ?? initialPayment
    }
    
    var isDeleted: Bool {
        store.payment(id: initialPayment.id) == nil
    }
    
    var statusText: String {
        guard !payment.isArchived else { return L10n("PaymentDetail.inactive") }
        return item.duePeriod?.longTitle ?? L10n("Due.finished")
    }
    
    var amount: MoneyStrings {
        item.amount
    }
    
    var nextDateText: String? {
        payment.isArchived ? nil : item.dueDate.map { days.string($0) }
    }
    
    var lastDateText: String? {
        guard let last = payment.lastBillDate else { return nil }
        
        var scheduled = payment
        scheduled.pauses = []
        return days.string(recurrence.lastDueDate(for: scheduled) ?? last)
    }
    
    var remaining: MoneyStrings? {
        remainingDates.flatMap { dates in payment.amount.map { money($0 * Decimal(dates.count)) } }
    }
    
    var kindText: String {
        payment.kind.title
    }
    
    var firstDateText: String {
        days.string(payment.firstBillDate)
    }
    
    var cycleText: String {
        payment.cycle.title
    }
    
    var reminderText: String {
        guard payment.reminder == .none || purchases.isPremium else { return L10n("PaymentDetail.reminder.locked") }
        return isReminderMuted ? L10n("PaymentDetail.reminder.off") : payment.reminder.title
    }
    
    var isReminderMuted: Bool {
        isNotificationsOff && payment.reminder != .none && purchases.isPremium
    }
    
    var settingsHint: String {
        L10n("PaymentForm.Notifications.openSettings")
    }
    
    var categoryText: String? {
        categoryStore.category(id: payment.categoryID)?.title
    }
    
    var websiteURL: URL? {
        websites.url(from: payment.website)
    }
    
    var history: PaymentHistory {
        historyCalculator.history(of: payment, today: today)
    }
    
    var canMarkPaid: Bool {
        latestDueDate != nil
    }
    
    var paidTitle: String {
        guard let date = latestDueDate, payment.paidAmount(on: date) != nil else { return L10n("PaidAmount.mark") }
        return String(format: L10n("PaidAmount.paid"), days.string(date))
    }
    
    var paidValue: String {
        latestDueDate.map { days.string($0) } ?? ""
    }
    
    var paidMoney: MoneyStrings? {
        latestDueDate.flatMap { payment.paidAmount(on: $0) }.map { money($0) }
    }
    
    var activityTitle: String {
        payment.activityTitle
    }
    
    var pausedHint: String? {
        guard let start = payment.pausedSince else { return nil }
        return String(format: L10n("PaymentDetail.paused.hint"), days.string(start))
    }
    
    var nextPaymentTitle: String {
        L10n("PaymentDetail.nextPayment")
    }
    
    var upcomingTitle: String {
        L10n("PaymentDetail.upcoming")
    }
    
    var firstDateTitle: String {
        L10n("PaymentForm.firstBillDate")
    }
    
    var lastDateTitle: String {
        L10n("PaymentForm.lastBillDate")
    }
    
    var remainingTitle: String {
        L10n("\(remainingDates?.count ?? 0) PaymentDetail.remaining")
    }
    
    var kindTitle: String {
        L10n("Export.kind")
    }
    
    var websiteTitle: String {
        L10n("PaymentForm.website")
    }
    
    var reminderTitle: String {
        L10n("PaymentForm.reminder")
    }
    
    var totalTitle: String {
        L10n("PaymentDetail.totalSpent")
    }
    
    private var today = AppDependencies.now
    
    private var remainingDates: [Date]? {
        guard !payment.isArchived else { return nil }
        return recurrence.remainingDueDates(for: payment, from: today)
    }
    
    private var latestDueDate: Date? {
        recurrence.latestDueDate(for: payment, today: today)
    }
    
    private var item: PaymentItem {
        factory.item(for: payment, today: today)
    }
    
    private var days: DayFormatter {
        Formatters.current.day
    }
    
    private var formatter: MoneyFormatter {
        Formatters.current.money
    }
    
    let actions = PaymentActions()
    let titles = CommonTitles()
    let settingsURL = AppLink.settings.url
    
    private let initialPayment: Payment
    private let store = PaymentStore.shared
    private let purchases = PurchaseManager.shared
    private let categoryStore = CategoryStore.shared
    private let factory = PaymentItemFactory()
    private let historyCalculator = PaymentHistoryCalculator()
    private let recurrence = RecurrenceCalculator()
    private let websites = WebsiteParser()
    private let reminders = ReminderManager.shared
    
    init(payment: Payment) {
        initialPayment = payment
    }
    
    // MARK: - Actions
    
    func checkNotifications() async {
        isNotificationsOff = await !reminders.isAllowed()
    }
    
    func refreshToday() {
        today = AppDependencies.now
    }
    
    func edit() {
        actions.edit(payment)
    }
    
    func markLatestPaid() {
        guard let date = latestDueDate else { return }
        actions.markPaid(payment, on: date)
    }
    
    func markPaid(_ entry: HistoryEntry) {
        guard canSetPaid(entry) else { return }
        actions.markPaid(payment, on: entry.date)
    }
    
    func toggleActivity() {
        actions.toggleActivity(of: payment)
    }
    
    func requestDelete() {
        actions.requestDelete(payment)
    }
    
    // MARK: - History
    
    func canSetPaid(_ entry: HistoryEntry) -> Bool {
        entry.date <= today
    }
    
    func money(_ amount: Decimal?) -> MoneyStrings {
        formatter.strings(amount, code: payment.currencyCode)
    }
    
    func dateText(for entry: HistoryEntry) -> String {
        days.string(entry.date)
    }
    
    func numberText(for entry: HistoryEntry) -> String {
        entry.isUpcoming ? upcomingTitle : String(format: L10n("PaymentDetail.paymentNumber"), entry.number)
    }
}
