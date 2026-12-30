//
//  TrendsViewModel.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class TrendsViewModel {
    var isShowingRange = false
    var isShowingBalance = false
    
    var side = CashflowSide.outflow {
        didSet { resetFocus() }
    }
    
    var presetRange: CashflowRange? {
        get { isCustom ? nil : selectedRange }
        set {
            guard let newValue else { return }
            choose(newValue)
        }
    }
    
    var customSpan: MonthSpan {
        didSet {
            defaults.set(customSpan.first, forKey: Self.firstKey)
            defaults.set(customSpan.last, forKey: Self.lastKey)
        }
    }
    
    var isEmpty: Bool {
        guard isHistoryLoaded else { return !history.hasRecords }
        return !months.contains { $0.income.amount != 0 || $0.outgoing.amount != 0 }
    }
    
    var isHistoryLoaded: Bool {
        history.months != nil
    }
    
    var historyKey: [AnyHashable] {
        history.key + [Calendar.zazuna.dayString(from: today)]
    }
    
    var isBalanceShown: Bool {
        balanceSettings.isOn
    }
    
    var balanceHeader: BalanceHeaderItem? {
        balanceService.current.map { balanceFactory.header(of: $0.summary, baseCode: $0.baseCode) }
    }
    
    var balanceTitle: String {
        L10n("Balance.title")
    }
    
    var isPremium: Bool {
        purchases.isPremium
    }
    
    var isAssistantShown: Bool {
        ai.isAssistantShown
    }
    
    var assistantTitle: String {
        L10n("Assistant.title")
    }
    
    var hasSetAside: Bool {
        guard isHistoryLoaded else { return history.hasIncomeParts }
        return months.contains { $0.setAside > 0 }
    }
    
    var isKeyStale: Bool {
        guard let selectedKey else { return false }
        return !shown.contains { $0.amounts[selectedKey] != nil }
    }
    
    var windowID: MonthSpan {
        span
    }
    
    var periodTitle: String {
        formatter.period(from: calculator.start(ofMonth: span.first), to: calculator.start(ofMonth: span.last))
    }
    
    var selectedTitle: String? {
        selection.map { formatter.monthYear($0) }
    }
    
    var isCustom: Bool {
        selectedRange == .custom
    }
    
    var canGoBack: Bool {
        historyFirst.map { span.first > $0 } ?? false
    }
    
    var canGoForward: Bool {
        span.last < current
    }
    
    var isBackLocked: Bool {
        canGoBack && calculator.isLocked(span.shifted(by: -span.count), current: current, isPremium: isPremium)
    }
    
    var isWindowLocked: Bool {
        content.isLocked
    }
    
    var chart: CashflowChartData {
        content.chart
    }
    
    var values: [FlowTile] {
        content.values
    }
    
    var shares: [CostShare] {
        content.shares
    }
    
    var rows: [FlowRowItem] {
        content.rows
    }
    
    var chartTitle: String {
        content.title
    }
    
    var summary: String {
        content.summary
    }
    
    var lockedText: String? {
        chart.lockedTitle
    }
    
    var lockedLabel: String {
        [L10n("Trends.premium"), chart.lockedTitle].compactMap(\.self).joined(separator: ", ")
    }
    
    var emptySideText: String {
        side == .income ? L10n("Trends.empty.income") : L10n("Trends.empty.outflow")
    }
    
    var emptySideAddTitle: String {
        (side == .income ? JournalKind.income : JournalKind.spending).addTitle
    }
    
    var lockedTitle: String {
        L10n("Trends.closed")
    }
    
    var footnote: String? {
        content.omitted.excludedText
    }
    
    var emptyMessage: String {
        months.isEmpty ? L10n("Trends.Empty.message") : L10n("Trends.Empty.waiting")
    }
    
    var title: String {
        RootTab.trends.title
    }
    
    var incomeTitle: String {
        L10n("Income.title")
    }
    
    var outflowTitle: String {
        L10n("Trends.outflow")
    }
    
    var rangeTitle: String {
        L10n("Trends.range")
    }
    
    var customTitle: String {
        CashflowRange.custom.title
    }
    
    var earlierTitle: String {
        L10n("Trends.earlier")
    }
    
    var laterTitle: String {
        L10n("Trends.later")
    }
    
    var premiumTitle: String {
        L10n("Trends.premium")
    }
    
    var premiumHint: String {
        L10n("Paywall.message.trends")
    }
    
    var clearTitle: String {
        L10n("Trends.focus.clear")
    }
    
    var changeRangeHint: String {
        L10n("Trends.range.hint")
    }
    
    var emptyTitle: String {
        L10n("Trends.Empty.title")
    }
    
    var emptyChartText: String {
        L10n("Ledger.Empty.period")
    }
    
    var code: String {
        history.baseCode ?? currency.baseCode
    }
    
    var locale: Locale {
        languages.locale
    }
    
    var current: Int {
        calculator.number(of: today)
    }
    
    var historyFirst: Int? {
        months.first.map { calculator.number(of: $0.start) }
    }
    
    private var selectedRange = CashflowRange.halfYear
    private var page = 0
    private var selection: Date?
    private var selectedKey: FlowKey?
    private var today = AppDependencies.now
    private var rangeBeforeSheet: (range: CashflowRange, page: Int)?
    
    private var span: MonthSpan {
        calculator.span(of: selectedRange, custom: customSpan, page: page, current: current)
    }
    
    private var lockedCount: Int {
        calculator.lockedSpan(of: span, current: current, isPremium: isPremium)?.count ?? 0
    }
    
    private var months: [FlowMonth] {
        history.months ?? []
    }
    
    private var shown: [FlowMonth] {
        calculator.months(in: span, of: months)
    }
    
    private var content: TrendsContent {
        let key: [AnyHashable] = [history.version, span, lockedCount, selection, side, focus.id, selectedKey, locale]
        
        return contentCache.value(for: key) {
            factory.content(
                of: shown,
                lockedCount: lockedCount,
                selection: selection,
                side: side,
                focusID: focus.id,
                selectedKey: selectedKey,
                today: today
            )
        }
    }
    
    private var factory: TrendsItemFactory {
        TrendsItemFactory(code: code, categories: categoryStore.categories, formatter: formatter)
    }
    
    private var formatter: CashflowFormatter {
        CashflowFormatter(locale: locale)
    }
    
    private var calculator: CashflowCalculator {
        CashflowCalculator(calendar: .zazuna)
    }
    
    private var focusedCategoryID: UUID? {
        selectedKey?.categoryID ?? focus.id.flatMap { UUID(uuidString: $0) }
    }
    
    let focus = ShareFocus()
    let titles = CommonTitles()
    let history = TrendsHistory()
    
    private let router = AppRouter.shared
    private let categoryStore = CategoryStore.shared
    private let balanceStore = BalanceStore.shared
    private let balanceService = BalanceService.shared
    private let balanceSettings = BalanceSettings.shared
    private let balanceFactory = BalanceItemFactory()
    private let currency = CurrencyManager.shared
    private let purchases = PurchaseManager.shared
    private let haptics = HapticsManager.shared
    private let contentCache = KeyedCache<TrendsContent>()
    private let defaults = AppDependencies.defaults
    private let ai = AIManager.shared
    private let languages = LanguageManager.shared
    
    private static let firstKey = AppStorageKey.trendsFirstMonth.key
    private static let lastKey = AppStorageKey.trendsLastMonth.key
    
    init() {
        customSpan = Self.savedSpan(current: CashflowCalculator(calendar: .zazuna).number(of: AppDependencies.now))
    }
    
    // MARK: - Actions
    
    func add(_ kind: CategoryKind) {
        router.start(kind)
    }
    
    func addToSide() {
        router.start(side == .income ? .income : .spending)
    }
    
    func openBalance() {
        if balanceStore.hasRecords {
            isShowingBalance = true
        } else {
            router.openBalanceForm(balanceService.newDraft())
        }
    }
    
    func openAssistant() {
        router.openAssistant(AssistantEntry(month: selection, categoryID: focusedCategoryID, side: side))
    }
    
    func refreshAI() {
        ai.refreshQuota()
    }
    
    func showPremium() {
        router.paywall = .trends
    }
    
    func addTitle(of kind: CategoryKind) -> String {
        switch kind {
        case .subscription: L10n("Trends.add.subscription")
        case .expense: L10n("Trends.add.expense")
        case .spending: L10n("Trends.add.spending")
        case .income: L10n("Trends.add.income")
        }
    }
    
    func addHint(of kind: CategoryKind) -> String {
        switch kind {
        case .subscription: L10n("Trends.add.subscription.hint")
        case .expense: L10n("Trends.add.expense.hint")
        case .spending: L10n("Trends.add.spending.hint")
        case .income: L10n("Trends.add.income.hint")
        }
    }
    
    // MARK: - Chart window
    
    func tap(_ date: Date) {
        let month = calculator.start(ofMonth: calculator.number(of: date))
        
        guard !isLocked(month) else {
            showPremium()
            return
        }
        
        guard span.count > 1 else { return }
        
        selection = month == selection ? nil : month
        haptics.play(.selection)
    }
    
    func clearSelection() {
        selection = nil
    }
    
    func showRange() {
        rangeBeforeSheet = (selectedRange, page)
        isShowingRange = true
    }
    
    func rangeClosed() {
        guard let previous = rangeBeforeSheet else { return }
        
        rangeBeforeSheet = nil
        selectedRange = previous.range
        page = previous.page
        selection = nil
    }
    
    func goBack() {
        guard canGoBack else { return }
        
        guard !isBackLocked else {
            showPremium()
            return
        }
        
        page += 1
        selection = nil
    }
    
    func goForward() {
        guard canGoForward else { return }
        
        page -= 1
        selection = nil
    }
    
    func apply(_ span: MonthSpan) {
        rangeBeforeSheet = nil
        customSpan = span
        selectedRange = .custom
        page = 0
        selection = nil
    }
    
    func loadHistory() async {
        await history.load(today: today)
    }
    
    func refreshToday() {
        today = AppDependencies.now
        
        if let selection, !span.numbers.contains(where: { calculator.start(ofMonth: $0) == selection }) {
            self.selection = nil
        }
    }
    
    func premiumChanged() {
        guard !isPremium else { return }
        
        page = 0
        selection = nil
    }
    
    // MARK: - Focus
    
    func select(_ row: FlowRowItem) {
        selectedKey = selectedKey == row.key ? nil : row.key
        haptics.play(.selection)
    }
    
    func clearFocus() {
        if selectedKey != nil {
            selectedKey = nil
        } else {
            focus.clear()
        }
        
        haptics.play(.selection)
    }
    
    func focusChanged() {
        selectedKey = nil
    }
    
    func keepFocus() {
        focus.keep(in: shares)
    }
    
    func dropStaleKey() {
        guard isKeyStale else { return }
        selectedKey = nil
    }
    
    func emptinessChanged() {
        selection = nil
        resetFocus()
    }
    
    // MARK: - Helpers
    
    private func isLocked(_ month: Date) -> Bool {
        calculator.lockedSpan(of: span, current: current, isPremium: isPremium)?.contains(calculator.number(of: month)) ?? false
    }
    
    private func choose(_ range: CashflowRange) {
        selectedRange = range
        page = 0
        selection = nil
    }
    
    private func resetFocus() {
        focus.clear()
        selectedKey = nil
    }
    
    private static func savedSpan(current: Int) -> MonthSpan {
        let defaults = AppDependencies.defaults
        let first = defaults.integer(forKey: firstKey)
        let last = defaults.integer(forKey: lastKey)
        guard first > 0, first <= last, last <= current else { return MonthSpan(first: current - 5, last: current) }
        return MonthSpan(first: first, last: last)
    }
}
