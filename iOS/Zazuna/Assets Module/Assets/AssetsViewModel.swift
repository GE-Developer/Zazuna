//
//  AssetsViewModel.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class AssetsViewModel {
    var segment: AssetsSegment {
        get { router.assetsSegment }
        set { router.assetsSegment = newValue }
    }
    
    var items: [AssetItem] {
        let today = self.today
        return calculator.sorted(shownAssets, convert: currency.convertToBase).map { factory.item(for: $0, today: today) }
    }
    
    var lockedItems: [AssetItem] {
        isFocused ? [] : store.lockedAssets.map { factory.item(for: $0) }
    }
    
    var shares: [CostShare] {
        group.shares
    }
    
    var lastAddedAsset: Asset? {
        store.lastAdded
    }
    
    var hasAssets: Bool {
        !store.assets.isEmpty
    }
    
    var totalAmount: MoneyStrings {
        money.roundedStrings(shownSummary.amount, code: currency.baseCode)
    }
    
    var notes: [String] {
        let unvalued = shownAssets.filter { $0.amount == nil }.count
        return shownSummary.footerNotes + (unvalued > 0 ? [String(format: L10n("Assets.unvalued"), unvalued)] : [])
    }
    
    var isHeaderShown: Bool {
        segment == .assets ? hasAssets : debts.hasActiveDebts
    }
    
    var headerTitle: String {
        segment == .assets ? totalTitle : debts.headerTitle
    }
    
    var headerAmount: MoneyStrings {
        segment == .assets ? totalAmount : debts.headerAmount
    }
    
    var headerShares: [CostShare] {
        segment == .assets ? shares : debts.shares
    }
    
    var headerFocus: ShareFocus {
        segment == .assets ? focus : debts.focus
    }
    
    var headerNotes: [String] {
        segment == .assets ? notes : debts.notes
    }
    
    var needText: String? {
        segment == .debts ? debts.needText : nil
    }
    
    var title: String {
        L10n("Tab.assets")
    }
    
    var totalTitle: String {
        L10n("Assets.total")
    }
    
    var addTitle: String {
        segment.addTitle
    }
    
    var segmentTitle: String {
        L10n("Segment.title")
    }
    
    var editTitle: String {
        L10n("Payments.Menu.edit")
    }
    
    var emptyTitle: String {
        L10n("Assets.Empty.title")
    }
    
    var emptyMessage: String {
        L10n("Assets.Empty.message")
    }
    
    var settingsTitle: String {
        L10n("Settings.title")
    }
    
    private var today = Date.now
    
    private var group: ShareGroup {
        let assets = store.assets
        let key: [AnyHashable] = [assets, currency.baseCode, currency.rates, LanguageManager.shared.locale]
        
        return shareCache.value(for: key) {
            shareFactory.assets(assets)
        }
    }
    
    private var focusedShare: CostShare? {
        guard focus.id != nil else { return nil }
        return focus.share(in: shares)
    }
    
    private var isFocused: Bool {
        focusedShare != nil
    }
    
    private var shownAssets: [Asset] {
        guard let share = focusedShare else { return store.assets }
        
        let group = self.group
        return store.assets.filter { group.contains(shareFactory.categoryID(of: $0.category), in: share) }
    }
    
    private var shownSummary: CostSummary {
        isFocused ? calculator.summary(of: shownAssets, convert: currency.convertToBase) : group.summary
    }
    
    private var money: MoneyFormatter {
        Formatters.current.money
    }
    
    let actions = AssetActions()
    let debts = DebtListViewModel()
    let focus = ShareFocus()
    let router = AppRouter.shared
    
    private let store = AssetStore.shared
    private let entryStore = AssetEntryStore.shared
    private let currency = CurrencyManager.shared
    private let calculator = AssetCalculator()
    private let factory = AssetItemFactory()
    private let shareFactory = ShareGroupFactory()
    private let shareCache = KeyedCache<ShareGroup>()
    private let ledger = AssetLedgerCalculator()
    
    func add() {
        router.add(segment)
    }
    
    func segmentChanged() {
        focus.clear()
        debts.focus.clear()
    }
    
    func keepFocus() {
        focus.keep(in: shares)
        debts.keepFocus()
    }
    
    func refreshToday() {
        today = .now
        debts.refreshToday()
    }
    
    func addKinds(for asset: Asset) -> [AssetEntryKind] {
        ledger.kindOrder(of: entryStore.entries(of: asset.id), category: asset.category)
    }
    
    func addEntryTitle(_ kind: AssetEntryKind) -> String {
        kind == .income ? L10n("Ledger.add.income") : L10n("Ledger.add.expense")
    }
    
    func addEntry(_ kind: AssetEntryKind, to asset: Asset) {
        router.addEntry(kind, to: asset)
    }
    
    func revealLastAdded() {
        guard let asset = store.lastAdded else { return }
        focus.reveal(shareFactory.categoryID(of: asset.category), in: group)
    }
}
