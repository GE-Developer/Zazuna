//
//  PaymentFormViewModel.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class PaymentFormViewModel {
    var payment: Payment
    var amount: AmountInput
    var isShowingNotificationsAlert = false
    var isShowingPriceQuestion = false
    var isShowingCurrencyQuestion = false
    var isShowingCategories = false
    var paywall: PaywallReason?
    
    var iconSuggestions: [IconSuggestion] {
        let logo = ServiceCatalog.shared.service(named: payment.name)?.icon ?? .letter
        
        let fixed = [PaymentIcon.letter, logo, initialPayment.icon].map {
            IconSuggestion(name: $0 == .letter ? letterTitle : payment.name, icon: $0)
        }
        
        let isListed = (fixed + foundIcons).contains { $0.icon == payment.icon }
        let selected = isListed ? [] : [IconSuggestion(name: payment.name, icon: payment.icon)]
        
        var known: Set<PaymentIcon> = []
        return (fixed.prefix(1) + selected + fixed.dropFirst() + foundIcons).filter { known.insert($0.icon).inserted }
    }
    
    var hasIconSuggestions: Bool {
        iconSuggestions.count > 1
    }
    
    var title: String {
        isNew ? payment.kind.addTitle : payment.kind.editTitle
    }
    
    var hasChanges: Bool {
        payment != initialPayment || amount.hasChanges
    }
    
    var canRemind: Bool {
        purchases.isPremium
    }
    
    var icon: PaymentIcon {
        get { payment.icon }
        set {
            payment.icon = newValue
            haptics.play(.selection)
        }
    }
    
    var firstBillDate: Date {
        get { payment.firstBillDate }
        set {
            payment.firstBillDate = newValue
            adjustEndDate()
        }
    }
    
    var cycle: BillingCycle {
        get { payment.cycle }
        set {
            payment.cycle = newValue
            adjustEndDate()
        }
    }
    
    var hasEndDate: Bool {
        get { payment.lastBillDate != nil }
        set {
            isEndDateChosen = false
            payment.lastBillDate = newValue ? endDates.defaultEnd(for: payment) : nil
        }
    }
    
    var lastBillDate: Date {
        get { payment.lastBillDate ?? endDates.defaultEnd(for: payment) }
        set {
            isEndDateChosen = true
            payment.lastBillDate = newValue
            adjustEndDate()
        }
    }
    
    var endDateRange: PartialRangeFrom<Date> {
        Calendar.zazuna.startOfDay(for: payment.firstBillDate)...
    }
    
    var endDateSummary: String? {
        guard
            payment.lastBillDate != nil,
            let count = recurrence.remainingDueDates(for: payment, from: payment.firstBillDate)?.count
        else { return nil }
        
        let payments = L10n("\(count) PaymentForm.payments")
        guard let amount = amount.value, count > 0 else { return payments }
        
        let total = formatter.trimmedStrings(amount * Decimal(count), code: payment.currencyCode).full
        return String(format: L10n("PaymentForm.endSummary"), payments, total)
    }
    
    var canSave: Bool {
        !editedPayment.name.isEmpty
    }
    
    var categoryKind: CategoryKind {
        CategoryKind(payment.kind)
    }
    
    var categories: [PaymentCategory] {
        recency.ordered(categoryStore.categories(of: categoryKind))
    }
    
    var websiteHint: String? {
        let text = payment.website.trimmingCharacters(in: .whitespaces)
        return text.isEmpty || websites.url(from: text) != nil ? nil : L10n("PaymentForm.website.hint")
    }
    
    var isDeleted: Bool {
        !isNew && store.payment(id: payment.id) == nil
    }
    
    var deleteTitle: String {
        L10n("PaymentForm.delete")
    }
    
    var priceQuestion: String {
        L10n("PaymentForm.price.question")
    }
    
    var newPriceTitle: String {
        L10n("PaymentForm.price.new")
    }
    
    var fixPriceTitle: String {
        L10n("PaymentForm.price.fix")
    }
    
    var currencyQuestion: String {
        L10n("PaymentForm.currency.question")
    }
    
    var currencyMessage: String {
        L10n("PaymentForm.currency.message")
    }
    
    var changeCurrencyTitle: String {
        L10n("PaymentForm.currency.change")
    }
    
    var letterTitle: String {
        L10n("PaymentForm.icon.letter")
    }
    
    var dateTitle: String {
        L10n("PaymentForm.firstBillDate")
    }
    
    var hasEndDateTitle: String {
        L10n("PaymentForm.hasEndDate")
    }
    
    var endDateTitle: String {
        L10n("PaymentForm.lastBillDate")
    }
    
    var websiteTitle: String {
        L10n("PaymentForm.website")
    }
    
    var reminderTitle: String {
        L10n("PaymentForm.reminder")
    }
    
    var notificationsAlertTitle: String {
        L10n("PaymentForm.Notifications.title")
    }
    
    var notificationsAlertMessage: String {
        L10n("PaymentForm.Notifications.message")
    }
    
    var openSettingsTitle: String {
        L10n("PaymentForm.Notifications.openSettings")
    }
    
    private var foundIcons: [IconSuggestion] = []
    private var initialPayment: Payment
    private var isEndDateChosen = false
    private var isReminderChecked = false
    
    private var formatter: MoneyFormatter {
        Formatters.current.money
    }
    
    private var editedPayment: Payment {
        editor.edited(payment, amount: amount.value, from: initialPayment)
    }
    
    private var isAvailable: Bool {
        guard isNew else { return store.payment(id: payment.id) != nil }
        return store.canAdd
    }
    
    private var hasPastPayments: Bool {
        !isNew && history.history(of: initialPayment, today: AppDependencies.now).entries.contains { !$0.isUpcoming }
    }
    
    let actions = PaymentActions()
    let titles = CommonTitles()
    let isNew: Bool
    let hints: AIMarkHints
    let systemSettingsURL = AppLink.settings.url
    let earliestDate = Calendar.zazuna.date(fromDay: "2000-01-01") ?? .distantPast
    
    private let router = AppRouter.shared
    private let categoryStore = CategoryStore.shared
    private let purchases = PurchaseManager.shared
    private let store = PaymentStore.shared
    private let iconSearch = IconSearchService()
    private let recency: CategoryRecency
    private let haptics = HapticsManager.shared
    private let reminders = ReminderManager.shared
    private let history = PaymentHistoryCalculator()
    private let websites = WebsiteParser()
    private let recurrence = RecurrenceCalculator()
    private let endDates = EndDatePolicy()
    private let editor = PaymentEditor()
    
    init(payment: Payment, original: Payment? = nil, isNew: Bool, marks: Set<AIField> = []) {
        self.payment = payment
        initialPayment = original ?? payment
        recency = CategoryRecency(uses: PaymentStore.shared.payments.map { ($0.categoryID, $0.createdAt) })
        self.isNew = isNew
        hints = AIMarkHints(marks: marks)
        amount = AmountInput(payment.amount)
        isEndDateChosen = payment.lastBillDate != nil
    }
    
    // MARK: - Actions
    
    func selectionChanged() {
        haptics.play(.selection)
    }
    
    func requestDelete() {
        actions.requestDelete(initialPayment)
    }
    
    func searchIcons() async {
        let name = payment.name.trimmingCharacters(in: .whitespacesAndNewlines)
        let needsIcons = payment.name != initialPayment.name || initialPayment.icon == .letter
        
        guard payment.kind == .subscription, needsIcons, name.count > 1 else {
            foundIcons = []
            return
        }
        
        try? await Task.sleep(for: .milliseconds(600))
        guard !Task.isCancelled else { return }
        
        let region = Locale.current.region?.identifier ?? "US"
        let found = await iconSearch.search(name, region: region)
        guard !Task.isCancelled else { return }
        foundIcons = found
        showServiceIcon()
    }
    
    func reminderChanged() async {
        guard payment.reminder != .none else { return }
        guard await !reminders.requestAuthorization() else { return }
        
        payment.reminder = .none
        isShowingNotificationsAlert = true
    }
    
    func reminderOnAppear() async {
        guard !isReminderChecked else { return }
        isReminderChecked = true
        
        guard isNew || payment.reminder != initialPayment.reminder else { return }
        await reminderChanged()
    }
    
    // MARK: - Saving
    
    func save() -> Bool {
        guard canSave else { return false }
        
        guard isAvailable else {
            paywall = .limit
            return false
        }
        
        let edited = editedPayment
        let hasPast = hasPastPayments
        
        if editor.needsCurrencyQuestion(edited, initial: initialPayment, hasPastPayments: hasPast) {
            isShowingCurrencyQuestion = true
            return false
        }
        
        if editor.needsPriceQuestion(edited, initial: initialPayment, hasPastPayments: hasPast) {
            isShowingPriceQuestion = true
            return false
        }
        
        return finish(edited)
    }
    
    func save(keepingOldPrice: Bool) -> Bool {
        finish(editor.priced(editedPayment, keepingOldPrice: keepingOldPrice, from: initialPayment, today: AppDependencies.now))
    }
    
    func confirmCurrency() -> Bool {
        finish(editedPayment)
    }
    
    // MARK: - Helpers
    
    private func showServiceIcon() {
        guard
            isNew,
            payment.icon == .letter,
            payment.name == initialPayment.name,
            let icon = ServiceCatalog.shared.icon(for: payment.name, among: foundIcons)
        else { return }
        
        payment.icon = icon
        initialPayment.icon = icon
    }
    
    private func adjustEndDate() {
        guard let end = endDates.end(for: payment, keepsChoice: isEndDateChosen) else { return }
        
        isEndDateChosen = isEndDateChosen && end == payment.lastBillDate
        payment.lastBillDate = end
    }
    
    private func finish(_ payment: Payment) -> Bool {
        guard actions.save(payment) else { return false }
        
        router.segment = PaymentsSegment(payment.kind)
        return true
    }
}
