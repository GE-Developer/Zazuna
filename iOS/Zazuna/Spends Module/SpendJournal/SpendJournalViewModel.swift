//
//  SpendJournalViewModel.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class SpendJournalViewModel {
    var isShowingComparison = false
    var isShowingMonths = false
    var paywall: PaywallReason?
    
    var month: Date {
        get { calendar.date(fromDay: "\(monthKey)-01") ?? today }
        set { monthKey = key(of: newValue) }
    }
    
    var hasSpends: Bool {
        !store.journalMonths.isEmpty
    }
    
    var isCurrentMonth: Bool {
        monthKey == key(of: today)
    }
    
    var months: [Date] {
        store.months(including: [currentMonth, month])
    }
    
    var days: [SpendDay] {
        factory.days(of: shownSpends, today: today, shares: group)
    }
    
    var shares: [CostShare] {
        group.shares
    }
    
    var lastAddedSpend: Spend? {
        store.lastAdded
    }
    
    var canCompare: Bool {
        kind == .spending && !comparable.months(today: today).isEmpty
    }
    
    var isPremium: Bool {
        purchases.isPremium
    }
    
    var headerTitle: String {
        dates.monthTitle(month, today: today)
    }
    
    var headerAmount: MoneyStrings {
        money.strings(shownSummary.amount, code: currency.baseCode)
    }
    
    var notes: [String] {
        shownSummary.footerNotes
    }
    
    var emptyMonthText: String {
        kind.emptyMonthText
    }
    
    var monthTitle: String {
        L10n("Spends.month")
    }
    
    var monthHint: String {
        L10n("Spends.month.hint")
    }
    
    var compareTitle: String {
        L10n("Compare.action")
    }
    
    var emptyTitle: String {
        kind.emptyTitle
    }
    
    var emptyMessage: String {
        kind.emptyMessage
    }
    
    var addTitle: String {
        kind.addTitle
    }
    
    var editTitle: String {
        L10n("Payments.Menu.edit")
    }
    
    var repeatTitle: String {
        L10n("Spends.repeat")
    }
    
    var noResultsTitle: String {
        L10n("Catalog.Empty.title")
    }
    
    var noResultsMessage: String {
        L10n("Spends.Search.empty")
    }
    
    var saveCount: Int {
        store.saveCount
    }
    
    private var monthKey: String
    private var today = Date.now
    
    private var monthSpends: [Spend] {
        store.spends(inMonthOf: month).filter { $0.planID == nil }
    }
    
    private var group: ShareGroup {
        let key: [AnyHashable] = [
            store.revision, month, categoryStore.categories,
            currency.baseCode, currency.rates, locale
        ]
        
        return shareCache.value(for: key) {
            shareFactory.journal(monthSpends)
        }
    }
    
    private var focusedShare: CostShare? {
        guard focus.id != nil else { return nil }
        return focus.share(in: shares)
    }
    
    private var isFocused: Bool {
        focusedShare != nil
    }
    
    private var shownSpends: [Spend] {
        guard let share = focusedShare else { return monthSpends }
        
        let group = self.group
        return monthSpends.filter { group.contains(shareFactory.categoryID(of: $0), in: share) }
    }
    
    private var shownSummary: CostSummary {
        isFocused ? totals.summary(of: shownSpends) : group.summary
    }
    
    private var currentMonth: Date {
        calendar.dateInterval(of: .month, for: today)?.start ?? today
    }
    
    private var calendar: Calendar {
        .zazuna
    }
    
    private var locale: Locale {
        LanguageManager.shared.locale
    }
    
    private var dates: SpendDateFormatter {
        Formatters.current.dates
    }
    
    private var money: MoneyFormatter {
        Formatters.current.money
    }
    
    let kind: JournalKind
    let actions = SpendActions()
    let focus = ShareFocus()
    let router = AppRouter.shared
    
    private let store: SpendStore
    private let categoryStore = CategoryStore.shared
    private let currency = CurrencyManager.shared
    private let purchases = PurchaseManager.shared
    private let haptics = HapticsManager.shared
    private let factory = SpendItemFactory()
    private let totals = MonthTotals()
    private let comparable = ComparableMonths()
    private let shareFactory = ShareGroupFactory()
    private let shareCache = KeyedCache<ShareGroup>()
    
    init(kind: JournalKind = .spending) {
        self.kind = kind
        store = .store(for: kind)
        monthKey = String(Calendar.zazuna.dayString(from: .now).prefix(7))
    }
    
    func refreshToday() {
        let wasCurrent = isCurrentMonth
        today = .now
        
        if wasCurrent {
            showCurrentMonth()
        }
    }
    
    func showCurrentMonth() {
        month = today
    }
    
    func showLastSaved() {
        guard let spend = store.lastSaved, spend.planID == nil else { return }
        month = spend.day
    }
    
    func revealLastAdded() {
        guard let spend = store.lastAdded else { return }
        focus.reveal(shareFactory.categoryID(of: spend), in: group)
    }
    
    func add() {
        router.addRecord(kind)
    }
    
    func showMonths() {
        isShowingMonths = true
    }
    
    func isSelected(_ month: Date) -> Bool {
        key(of: month) == monthKey
    }
    
    func select(_ month: Date) {
        self.month = month
        haptics.selectionChanged()
    }
    
    func compare() {
        if purchases.isPremium {
            isShowingMonths = false
            isShowingComparison = true
        } else {
            paywall = .compare
        }
    }
    
    func title(of month: Date) -> String {
        dates.monthTitle(month, today: today)
    }
    
    func found(_ query: String) -> [SpendDay] {
        let categoryIDs = categoryStore
            .categories(of: kind.categoryKind)
            .filter { $0.title.localizedStandardContains(query) }
            .map(\.id)
        
        return factory.days(of: store.search(query, categoryIDs: categoryIDs), today: today)
    }
    
    func edit(_ item: SpendItem) {
        router.spendForm = item.spend
    }
    
    func repeatToday(_ item: SpendItem) {
        actions.repeatToday(item.spend)
    }
    
    private func key(of date: Date) -> String {
        String(calendar.dayString(from: date).prefix(7))
    }
}
