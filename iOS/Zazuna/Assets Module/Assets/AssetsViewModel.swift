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
        return calculator.sorted(shownAssets, convert: currency.conversion).map { factory.item(for: $0, today: today) }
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
    
    var header: HeaderContent? {
        hasAssets ? HeaderContent(title: totalTitle, amount: totalAmount, shares: shares, focus: focus, notes: notes) : nil
    }
    
    var title: String {
        RootTab.assets.title
    }
    
    var addTitle: String {
        segment.addTitle
    }
    
    var emptyTitle: String {
        L10n("Assets.Empty.title")
    }
    
    var emptyMessage: String {
        L10n("Assets.Empty.message")
    }
    
    private var today = AppDependencies.now
    
    private var totalTitle: String {
        L10n("Assets.total")
    }
    
    private var totalAmount: MoneyStrings {
        money.roundedStrings(shownSummary.amount, code: currency.baseCode)
    }
    
    private var notes: [String] {
        shownSummary.footerNotes
    }
    
    private var group: ShareGroup {
        let assets = store.assets
        let key: [AnyHashable] = [assets, currency.baseCode, currency.rates, LanguageManager.shared.locale]
        
        return shareCache.value(for: key) {
            shareFactory.assets(assets)
        }
    }
    
    private var focusedShare: CostShare? {
        group.share(id: focus.id)
    }
    
    private var isFocused: Bool {
        focusedShare != nil
    }
    
    private var shownAssets: [Asset] {
        group.filtered(store.assets, by: focusedShare) { shareFactory.categoryID(of: $0.category) }
    }
    
    private var shownSummary: CostSummary {
        isFocused ? calculator.summary(of: shownAssets, convert: currency.conversion) : group.summary
    }
    
    private var money: MoneyFormatter {
        Formatters.current.money
    }
    
    let actions = AssetActions()
    let debts = DebtListViewModel()
    let focus = ShareFocus()
    let router = AppRouter.shared
    let titles = CommonTitles()
    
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
        debts.clearFocus()
    }
    
    func keepFocus() {
        focus.keep(in: shares)
        debts.keepFocus()
    }
    
    func refreshToday() {
        today = AppDependencies.now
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
