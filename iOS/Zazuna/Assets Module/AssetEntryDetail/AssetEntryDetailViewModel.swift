//
//  AssetEntryDetailViewModel.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class AssetEntryDetailViewModel {
    var revision: Int {
        store.revision
    }
    
    var title: String {
        item.title
    }
    
    var hasNote: Bool {
        !entry.note.isEmpty
    }
    
    var dayText: String {
        dates.dayTitle(entry.day, today: today)
    }
    
    var category: AssetEntryCategory {
        entry.category
    }
    
    var color: ShareColor {
        item.color
    }
    
    var amount: MoneyStrings {
        item.amount
    }
    
    var convertedText: String? {
        item.convertedText
    }
    
    var kindTitle: String {
        entry.kind.title
    }
    
    var categoryText: String {
        entry.category.title
    }
    
    var assetName: String {
        asset.name
    }
    
    var currencyText: String {
        entry.currencyCode
    }
    
    var convertedTitle: String {
        L10n("Ledger.assetCurrency")
    }
    
    var assetTitle: String {
        L10n("Ledger.asset")
    }
    
    var repeatTitle: String {
        L10n("Spends.repeat")
    }
    
    private(set) var entry: AssetEntry
    private(set) var isDeleted = false
    
    private var today = Date.now
    
    private var asset: Asset {
        assetStore.asset(id: entry.assetID) ?? Asset(id: entry.assetID, currencyCode: entry.currencyCode)
    }
    
    private var item: LedgerItem {
        factory.item(for: entry, asset: asset)
    }
    
    private var dates: SpendDateFormatter {
        Formatters.current.dates
    }
    
    let actions = AssetEntryActions()
    let titles = DetailTitles()
    
    private let store = AssetEntryStore.shared
    private let assetStore = AssetStore.shared
    private let router = AppRouter.shared
    private let factory = LedgerItemFactory()
    
    init(entry: AssetEntry) {
        self.entry = entry
    }
    
    func appeared() {
        router.ledgerAppeared(entry.assetID)
    }
    
    func disappeared() {
        router.ledgerDisappeared(entry.assetID)
    }
    
    func refreshToday() {
        today = .now
    }
    
    func reload() {
        if let entry = store.entry(id: entry.id) {
            self.entry = entry
        } else {
            isDeleted = true
        }
    }
    
    func edit() {
        router.entryForm = entry
    }
    
    func repeatToday() {
        actions.repeatToday(entry)
    }
    
    func requestDelete() {
        actions.requestDelete(item)
    }
}
