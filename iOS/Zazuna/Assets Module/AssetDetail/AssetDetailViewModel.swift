//
//  AssetDetailViewModel.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class AssetDetailViewModel {
    var period: LedgerPeriod
    var kindFilter: AssetEntryKind?
    
    var asset: Asset {
        store.asset(id: initialAsset.id) ?? initialAsset
    }
    
    var isDeleted: Bool {
        store.asset(id: initialAsset.id) == nil
    }
    
    var hasEntries: Bool {
        !entries.isEmpty
    }
    
    var lastSaved: AssetEntry? {
        entryStore.lastSaved
    }
    
    var categoryTitle: String {
        asset.category.title
    }
    
    var headerTitle: String {
        periodName
    }
    
    var headerAmount: MoneyStrings {
        factory.signed(shownAmount, code: asset.currencyCode)
    }
    
    var isHeaderIncome: Bool {
        shownAmount > 0
    }
    
    var headerValue: String {
        guard focusedShare != nil || activeKindFilter != nil else {
            return factory.spokenNet(shownAmount, code: asset.currencyCode)
        }
        
        return factory.spokenAmount(abs(shownAmount), kind: shownAmount > 0 ? .income : .expense, code: asset.currencyCode)
    }
    
    var showsTiles: Bool {
        Set(entries.map(\.kind)).count > 1
    }
    
    var shares: [CostShare] {
        group.shares
    }
    
    var trend: LedgerTrendText? {
        let trend = calculator.trend(
            of: entries,
            value: asset.amount,
            code: asset.currencyCode,
            today: today,
            exchange: currency.convert
        )
        
        let note = trend.flatMap { $0.excludedCount > 0 ? String(format: L10n("Ledger.trend.excluded"), $0.excludedCount) : nil }
        
        switch trend {
        case .yield(let net, let ratio, _):
            return LedgerTrendText(
                lead: L10n("Ledger.trend.lead"),
                money: factory.signed(net, code: asset.currencyCode).rounded,
                tail: nil,
                detail: String(format: L10n("Ledger.trend.yield"), Formatters.current.percent.ratioString(ratio)),
                isIncome: net > 0,
                note: note
            )
        case .ownership(let monthly, _):
            return LedgerTrendText(
                lead: L10n("Ledger.trend.owning"),
                money: money.roundedStrings(monthly, code: asset.currencyCode).full,
                tail: L10n("Ledger.trend.monthly"),
                detail: nil,
                isIncome: false,
                note: note
            )
        case nil:
            return nil
        }
    }
    
    var excludedText: String? {
        CostSummary(excludedCount: summary.excludedCount).excludedText
    }
    
    var groups: [LedgerGroup] {
        factory.groups(of: shownEntries, asset: asset, byMonth: !isMonth, today: today)
    }
    
    var months: [Date] {
        calculator.months(of: entries, today: today, keeping: period)
    }
    
    var years: [Date] {
        calculator.years(of: entries, today: today, keeping: period)
    }
    
    var addKinds: [AssetEntryKind] {
        calculator.kindOrder(of: entries, category: asset.category)
    }
    
    var amount: MoneyStrings {
        item.amount
    }
    
    var convertedText: String? {
        item.convertedText
    }
    
    var noteText: String {
        asset.note
    }
    
    var currencyText: String {
        asset.currencyCode
    }
    
    var addedText: String {
        days.string(asset.createdAt)
    }
    
    var emptyPeriodText: String {
        L10n("Ledger.Empty.period")
    }
    
    var emptyTitle: String {
        L10n("Ledger.Empty.title")
    }
    
    var emptyMessage: String {
        String(format: L10n("Ledger.Empty.message"), examples)
    }
    
    var periodTitle: String {
        L10n("Ledger.period")
    }
    
    var periodHint: String {
        L10n("Ledger.period.hint")
    }
    
    var allTimeTitle: String {
        L10n("Ledger.menu.all")
    }
    
    var addTitle: String {
        L10n("Ledger.add")
    }
    
    var editTitle: String {
        L10n("Payments.Menu.edit")
    }
    
    var repeatTitle: String {
        L10n("Spends.repeat")
    }
    
    var aboutTitle: String {
        L10n("Ledger.about")
    }
    
    var amountTitle: String {
        L10n("AssetForm.value")
    }
    
    var noteTitle: String {
        L10n("Spends.note")
    }
    
    var addedTitle: String {
        L10n("AssetDetail.added")
    }
    
    private var today = Date.now
    
    private var entries: [AssetEntry] {
        entryStore.entries(of: initialAsset.id)
    }
    
    private var periodEntries: [AssetEntry] {
        calculator.entries(entries, in: period)
    }
    
    private var summary: LedgerSummary {
        calculator.summary(of: periodEntries, code: asset.currencyCode, exchange: currency.convert)
    }
    
    private var group: ShareGroup {
        let key: [AnyHashable] = [entryStore.revision, period, asset.currencyCode, currency.rates, locale]
        let entries = periodEntries
        let code = asset.currencyCode
        
        return shareCache.value(for: key) {
            shareFactory.ledger(entries, code: code)
        }
    }
    
    private var focusedShare: CostShare? {
        guard focus.id != nil else { return nil }
        return focus.share(in: shares)
    }
    
    private var activeKindFilter: AssetEntryKind? {
        showsTiles ? kindFilter : nil
    }
    
    private var shownEntries: [AssetEntry] {
        if let share = focusedShare {
            let group = self.group
            return periodEntries.filter { $0.kind == .expense && group.contains($0.category.shareID, in: share) }
        }
        
        guard let activeKindFilter else { return periodEntries }
        return periodEntries.filter { $0.kind == activeKindFilter }
    }
    
    private var shownAmount: Decimal {
        if let share = focusedShare { return -share.amount }
        guard let activeKindFilter else { return summary.net }
        return activeKindFilter.sign * summary.amount(of: activeKindFilter)
    }
    
    private var isMonth: Bool {
        guard case .month = period else { return false }
        return true
    }
    
    private var periodName: String {
        switch period {
        case .month(let month): dates.monthTitle(month, today: today)
        case .year(let year): title(ofYear: year)
        case .all: L10n("Ledger.period.all")
        }
    }
    
    private var currentMonth: Date {
        Calendar.zazuna.dateInterval(of: .month, for: today)?.start ?? today
    }
    
    private var examples: String {
        switch asset.category {
        case .realEstate: L10n("Ledger.Empty.realEstate")
        case .vehicles: L10n("Ledger.Empty.vehicles")
        case .deposits: L10n("Ledger.Empty.deposits")
        case .cash: L10n("Ledger.Empty.cash")
        case .securities: L10n("Ledger.Empty.securities")
        case .crypto: L10n("Ledger.Empty.crypto")
        case .business: L10n("Ledger.Empty.business")
        case .valuables, .other: L10n("Ledger.Empty.other")
        }
    }
    
    private var item: AssetItem {
        itemFactory.item(for: asset)
    }
    
    private var locale: Locale {
        LanguageManager.shared.locale
    }
    
    private var days: DayFormatter {
        Formatters.current.day
    }
    
    private var dates: SpendDateFormatter {
        Formatters.current.dates
    }
    
    private var money: MoneyFormatter {
        Formatters.current.money
    }
    
    let actions = AssetActions()
    let entryActions = AssetEntryActions()
    let focus = ShareFocus()
    let titles = DetailTitles()
    
    private let initialAsset: Asset
    private let store = AssetStore.shared
    private let entryStore = AssetEntryStore.shared
    private let router = AppRouter.shared
    private let currency = CurrencyManager.shared
    private let haptics = HapticsManager.shared
    private let itemFactory = AssetItemFactory()
    private let factory = LedgerItemFactory()
    private let calculator = AssetLedgerCalculator()
    private let shareFactory = ShareGroupFactory()
    private let shareCache = KeyedCache<ShareGroup>()
    
    init(asset: Asset) {
        initialAsset = asset
        period = .month(Calendar.zazuna.dateInterval(of: .month, for: .now)?.start ?? .now)
        focus.currencyCode = asset.currencyCode
    }
    
    func appeared() {
        router.ledgerAppeared(initialAsset.id)
    }
    
    func disappeared() {
        router.ledgerDisappeared(initialAsset.id)
    }
    
    func refreshToday() {
        let wasCurrent = period == .month(currentMonth)
        today = .now
        
        if wasCurrent {
            period = .month(currentMonth)
        }
    }
    
    func keepKindFilter() {
        guard !showsTiles else { return }
        kindFilter = nil
    }
    
    func keepFocus() {
        focus.currencyCode = asset.currencyCode
        focus.keep(in: shares)
    }
    
    func focusChanged() {
        guard focus.id != nil else { return }
        kindFilter = nil
    }
    
    func select(_ kind: AssetEntryKind) {
        focus.clear()
        kindFilter = activeKindFilter == kind ? nil : kind
        haptics.selectionChanged()
    }
    
    func revealLastSaved() {
        guard let entry = entryStore.lastSaved, entry.assetID == initialAsset.id else { return }
        
        if calculator.entries([entry], in: period).isEmpty, let month = Calendar.zazuna.dateInterval(of: .month, for: entry.day) {
            period = .month(month.start)
        }
        
        if let kindFilter, kindFilter != entry.kind {
            self.kindFilter = nil
        }
        
        if entry.kind == .income {
            focus.clear()
        } else {
            focus.reveal(entry.category.shareID, in: group)
        }
    }
    
    func add(_ kind: AssetEntryKind) {
        router.addEntry(kind, to: asset)
    }
    
    func edit() {
        router.assetForm = asset
    }
    
    func edit(_ item: LedgerItem) {
        router.entryForm = item.entry
    }
    
    func repeatToday(_ item: LedgerItem) {
        entryActions.repeatToday(item.entry)
    }
    
    func requestDelete() {
        actions.requestDelete(asset)
    }
    
    func title(of kind: AssetEntryKind) -> String {
        kind == .income ? L10n("Ledger.tile.income") : L10n("Ledger.tile.expense")
    }
    
    func title(ofMonth month: Date) -> String {
        dates.monthTitle(month, today: today)
    }
    
    func title(ofYear year: Date) -> String {
        String(format: L10n("Ledger.period.year"), "\(Calendar.zazuna.component(.year, from: year))")
    }
    
    func tileAmount(_ kind: AssetEntryKind) -> MoneyStrings {
        factory.signed(kind.sign * summary.amount(of: kind), code: asset.currencyCode)
    }
    
    func tileValue(_ kind: AssetEntryKind) -> String {
        money.trimmedStrings(summary.amount(of: kind), code: asset.currencyCode).full
    }
    
    func tileHint(_ kind: AssetEntryKind) -> String {
        guard activeKindFilter != kind else { return L10n("Ledger.tile.hint.selected") }
        return kind == .income ? L10n("Ledger.tile.hint.income") : L10n("Ledger.tile.hint.expense")
    }
    
    func isSelected(_ kind: AssetEntryKind) -> Bool {
        activeKindFilter == kind
    }
    
    func isDimmed(_ kind: AssetEntryKind) -> Bool {
        activeKindFilter.map { $0 != kind } ?? false
    }
}
