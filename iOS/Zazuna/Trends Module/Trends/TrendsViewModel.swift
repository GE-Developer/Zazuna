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
    
    var side = CashflowSide.outflow {
        didSet { resetFocus() }
    }
    
    var presetRange: CashflowRange? {
        get { isCustom ? nil : selectedRange }
        set { newValue.map(choose) }
    }
    
    var customSpan: MonthSpan {
        didSet {
            defaults.set(customSpan.first, forKey: Self.firstKey)
            defaults.set(customSpan.last, forKey: Self.lastKey)
        }
    }
    
    var isEmpty: Bool {
        !history.contains { $0.income.amount != 0 || $0.outgoing.amount != 0 }
    }
    
    var isPremium: Bool {
        purchases.isPremium
    }
    
    var hasSetAside: Bool {
        history.contains { $0.setAside > 0 }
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
        selection.map(formatter.monthYear)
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
        side == .income ? L10n("Income.add") : L10n("Spends.add")
    }
    
    var lockedTitle: String {
        L10n("Trends.closed")
    }
    
    var footnote: String? {
        let assets = entryStore.hasEntries ? L10n("Balance.assets") : nil
        let lines = [totals.lockedNote, assets, content.omitted.footerText].compactMap(\.self)
        return lines.isEmpty ? nil : lines.joined(separator: "\n")
    }
    
    var emptyMessage: String {
        history.isEmpty ? L10n("Trends.Empty.message") : L10n("Trends.Empty.waiting")
    }
    
    var title: String {
        RootTab.trends.title
    }
    
    var settingsTitle: String {
        L10n("Settings.title")
    }
    
    var closeTitle: String {
        L10n("Settings.close")
    }
    
    var addTitle: String {
        L10n("Trends.add")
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
    
    var sideTitle: String {
        L10n("Segment.title")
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
    
    var monthAxisTitle: String {
        L10n("Spends.month")
    }
    
    var amountAxisTitle: String {
        L10n("Spends.amount")
    }
    
    var emptyTitle: String {
        L10n("Trends.Empty.title")
    }
    
    var emptyChartText: String {
        L10n("Ledger.Empty.period")
    }
    
    var code: String {
        currency.baseCode
    }
    
    var locale: Locale {
        LanguageManager.shared.locale
    }
    
    var current: Int {
        calculator.number(of: today)
    }
    
    var historyFirst: Int? {
        history.first.map { calculator.number(of: $0.start) }
    }
    
    private var selectedRange = CashflowRange.halfYear
    private var page = 0
    private var selection: Date?
    private var selectedKey: FlowKey?
    private var today = Date.now
    private var rangeBeforeSheet: (range: CashflowRange, page: Int)?
    
    private var span: MonthSpan {
        calculator.span(of: selectedRange, custom: customSpan, page: page, current: current)
    }
    
    private var lockedCount: Int {
        calculator.lockedSpan(of: span, current: current, isPremium: isPremium)?.count ?? 0
    }
    
    private var historyKey: [AnyHashable] {
        [
            paymentStore.payments, spendStore.revision, incomeStore.revision, categoryStore.categories,
            goalMoves.revision, goalStore.goals, currency.baseCode, currency.rates, Calendar.zazuna.startOfDay(for: today)
        ]
    }
    
    private var history: [FlowMonth] {
        historyCache.value(for: historyKey) {
            let incomes = incomeStore.allSpends()
            let months = calculator.months(
                payments: paymentStore.payments,
                spends: spendStore.allSpends(),
                incomes: incomes,
                categories: categoryStore.categories,
                today: today,
                baseCode: currency.baseCode,
                convert: currency.convertToBase
            )
            let setAside = goalCalculator.setAside(
                goalMoves.allMoves,
                incomes: Dictionary(incomes.map { ($0.id, $0) }) { first, _ in first },
                baseCode: currency.baseCode,
                convert: currency.convertToBase
            )
            
            return months.map { month in
                var month = month
                month.setAside = setAside[month.start] ?? 0
                return month
            }
        }
    }
    
    private var shown: [FlowMonth] {
        calculator.months(in: span, of: history)
    }
    
    private var content: TrendsContent {
        let key: [AnyHashable] = historyKey + [span, lockedCount, selection, side, focus.id, selectedKey, locale]
        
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
    
    let focus = ShareFocus()
    
    private let router = AppRouter.shared
    private let paymentStore = PaymentStore.shared
    private let spendStore = SpendStore.shared
    private let incomeStore = SpendStore.incomes
    private let entryStore = AssetEntryStore.shared
    private let goalStore = GoalStore.shared
    private let goalMoves = GoalMoveStore.shared
    private let goalCalculator = GoalCalculator()
    private let categoryStore = CategoryStore.shared
    private let currency = CurrencyManager.shared
    private let purchases = PurchaseManager.shared
    private let haptics = HapticsManager.shared
    private let totals = MonthTotals()
    private let historyCache = KeyedCache<[FlowMonth]>()
    private let contentCache = KeyedCache<TrendsContent>()
    private let defaults = UserDefaults.standard
    
    private static let firstKey = AppStorageKey.trendsFirstMonth.key
    private static let lastKey = AppStorageKey.trendsLastMonth.key
    
    init() {
        customSpan = Self.savedSpan(current: CashflowCalculator(calendar: .zazuna).number(of: .now))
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
    
    func add(_ kind: CategoryKind) {
        router.start(kind)
    }
    
    func tap(_ date: Date) {
        let month = calculator.start(ofMonth: calculator.number(of: date))
        
        guard !isLocked(month) else {
            router.paywall = .trends
            return
        }
        
        selection = month == selection ? nil : month
        haptics.selectionChanged()
    }
    
    func clearSelection() {
        selection = nil
    }
    
    func showPremium() {
        router.paywall = .trends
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
    
    func addToSide() {
        router.start(side == .income ? .income : .spending)
    }
    
    func goBack() {
        guard canGoBack else { return }
        
        guard !isBackLocked else {
            router.paywall = .trends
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
    
    func select(_ row: FlowRowItem) {
        selectedKey = selectedKey == row.key ? nil : row.key
        haptics.selectionChanged()
    }
    
    func clearFocus() {
        if selectedKey != nil {
            selectedKey = nil
        } else {
            focus.clear()
        }
        
        haptics.selectionChanged()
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
    
    func refreshToday() {
        today = .now
        
        if let selection, !span.numbers.contains(where: { calculator.start(ofMonth: $0) == selection }) {
            self.selection = nil
        }
    }
    
    func premiumChanged() {
        guard !isPremium else { return }
        
        page = 0
        selection = nil
    }
    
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
        let defaults = UserDefaults.standard
        let first = defaults.integer(forKey: firstKey)
        let last = defaults.integer(forKey: lastKey)
        guard first > 0, first <= last, last <= current else { return MonthSpan(first: current - 5, last: current) }
        return MonthSpan(first: first, last: last)
    }
}
