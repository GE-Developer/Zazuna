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
        set { monthKey = calendar.monthString(from: newValue) }
    }
    
    var hasSpends: Bool {
        !store.journalMonths.isEmpty
    }
    
    var months: [Date] {
        store.months(including: [currentMonth, month])
    }
    
    var days: [TotalGroup<SpendItem>] {
        factory.days(of: shownSpends, today: today, shares: group)
    }
    
    var foundDays: [TotalGroup<SpendItem>] {
        factory.days(of: foundSpends, today: today)
    }
    
    var showsNoResults: Bool {
        foundQuery != nil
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
    
    var header: HeaderContent {
        HeaderContent(title: headerTitle, amount: headerAmount, shares: shares, focus: focus, notes: notes)
    }
    
    var emptyMonthText: String {
        kind.emptyMonthText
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
    
    var noResultsMessage: String {
        L10n("Spends.Search.empty")
    }
    
    var saveCount: Int {
        store.saveCount
    }
    
    private(set) var foundQuery: String?
    
    private var monthKey: String
    private var today = AppDependencies.now
    private var foundSpends: [Spend] = []
    
    private var headerTitle: String {
        dates.monthTitle(month, today: today)
    }
    
    private var headerAmount: MoneyStrings {
        money.strings(shownSummary.amount, code: currency.baseCode)
    }
    
    private var notes: [String] {
        shownSummary.footerNotes
    }
    
    private var isCurrentMonth: Bool {
        monthKey == calendar.monthString(from: today)
    }
    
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
        group.share(id: focus.id)
    }
    
    private var isFocused: Bool {
        focusedShare != nil
    }
    
    private var shownSpends: [Spend] {
        group.filtered(monthSpends, by: focusedShare) { shareFactory.categoryID(of: $0) }
    }
    
    private var shownSummary: CostSummary {
        isFocused ? totals.summary(of: shownSpends) : group.summary
    }
    
    private var currentMonth: Date {
        calendar.monthStart(of: today)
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
    let titles = CommonTitles()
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
        monthKey = Calendar.zazuna.monthString(from: AppDependencies.now)
        actions.onDeleted = { [weak self] spend in self?.foundSpends.removeAll { $0.id == spend.id } }
    }
    
    func refreshToday() {
        let wasCurrent = isCurrentMonth
        today = AppDependencies.now
        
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
        calendar.monthString(from: month) == monthKey
    }
    
    func select(_ month: Date) {
        self.month = month
        haptics.play(.selection)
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
    
    func searchKey(for query: String) -> [AnyHashable] {
        [query, store.revision, categoryStore.revision]
    }
    
    func search(_ query: String) async {
        guard !query.isEmpty else {
            foundSpends = []
            foundQuery = nil
            return
        }
        
        if foundQuery != nil, query != foundQuery {
            try? await Task.sleep(for: Metrics.searchDelay)
        }
        
        guard let found = await KeyedLoad.value(key: { searchKey(for: query) }, load: { try await matches(for: query) }) else { return }
        
        foundSpends = found.value
        foundQuery = query
    }
    
    func edit(_ item: SpendItem) {
        actions.edit(item.spend)
    }
    
    func repeatToday(_ item: SpendItem) {
        actions.repeatToday(item.spend)
    }
    
    private func matches(for query: String) async throws -> [Spend] {
        let categoryIDs = categoryStore
            .categories(of: kind.categoryKind)
            .filter { $0.title.localizedStandardContains(query) }
            .map(\.id)
        
        return try await store.loadSearch(query, categoryIDs: categoryIDs)
    }
}
