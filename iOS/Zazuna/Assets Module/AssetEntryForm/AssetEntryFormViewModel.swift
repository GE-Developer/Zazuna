//
//  AssetEntryFormViewModel.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class AssetEntryFormViewModel {
    var entry: AssetEntry
    var amount: AmountInput
    
    var kind: AssetEntryKind {
        get { entry.kind }
        set { change(kind: newValue) }
    }
    
    var categories: [AssetEntryCategory] {
        calculator.categories(for: asset.category, kind: entry.kind, keeping: entry.category)
    }
    
    var title: String {
        isNew ? L10n("Ledger.new") : L10n("Ledger.edit")
    }
    
    var subtitle: String {
        asset.name
    }
    
    var hasChanges: Bool {
        entry != initialEntry || amount.hasChanges
    }
    
    var isDeleted: Bool {
        assetStore.asset(id: entry.assetID) == nil || (!isNew && store.entry(id: entry.id) == nil)
    }
    
    var isIncome: Bool {
        entry.kind == .income
    }
    
    var previewItem: LedgerItem {
        factory.item(for: editedEntry, asset: asset)
    }
    
    var canSave: Bool {
        (amount.value ?? 0) > 0
    }
    
    var today: Date {
        Calendar.zazuna.startOfDay(for: .now)
    }
    
    var kindTitle: String {
        L10n("Ledger.kind")
    }
    
    var deleteTitle: String {
        L10n("Ledger.delete")
    }
    
    private var autoCurrencyCode: String
    
    private var asset: Asset {
        assetStore.asset(id: entry.assetID) ?? Asset(id: entry.assetID, currencyCode: entry.currencyCode)
    }
    
    private var entries: [AssetEntry] {
        store.entries(of: entry.assetID)
    }
    
    private var editedEntry: AssetEntry {
        var edited = entry
        edited.note = entry.note.trimmingCharacters(in: .whitespacesAndNewlines)
        edited.amount = amount.value ?? 0
        edited.day = Calendar.zazuna.startOfDay(for: entry.day)
        
        let isRepriced = edited.amount != initialEntry.amount
            || edited.currencyCode != initialEntry.currencyCode
            || edited.assetCode != asset.currencyCode
            || edited.assetAmount == nil
        
        return isRepriced
            ? calculator.snapshot(of: edited, assetCode: asset.currencyCode, exchange: currency.convert)
            : edited
    }
    
    let actions = AssetEntryActions()
    let titles = FormTitles()
    let isNew: Bool
    
    private let initialEntry: AssetEntry
    private let store = AssetEntryStore.shared
    private let assetStore = AssetStore.shared
    private let currency = CurrencyManager.shared
    private let haptics = HapticsManager.shared
    private let factory = LedgerItemFactory()
    private let calculator = AssetLedgerCalculator()
    
    init(entry: AssetEntry) {
        self.entry = entry
        initialEntry = entry
        isNew = AssetEntryStore.shared.entry(id: entry.id) == nil
        amount = AmountInput(entry.amount > 0 ? entry.amount : nil)
        autoCurrencyCode = entry.currencyCode
    }
    
    func kindLabel(_ kind: AssetEntryKind) -> String {
        "\(kind == .income ? "+" : "\u{2212}") \(kind.title)"
    }
    
    func title(of category: AssetEntryCategory) -> String {
        category.title
    }
    
    func isSelected(_ category: AssetEntryCategory) -> Bool {
        category == entry.category
    }
    
    func select(_ category: AssetEntryCategory) {
        guard category != entry.category else { return }
        
        entry.category = category
        haptics.selectionChanged()
        
        let template = calculator.prefill(
            for: LedgerChoice(kind: entry.kind, category: category),
            in: entries,
            isAmountEmpty: amount.text.trimmingCharacters(in: .whitespaces).isEmpty,
            currencyCode: entry.currencyCode,
            isCurrencyChosen: entry.currencyCode != autoCurrencyCode
        )
        
        guard let template else { return }
        
        entry.currencyCode = template.currencyCode
        autoCurrencyCode = template.currencyCode
        amount.fill(template.amount)
    }
    
    func requestDelete() {
        actions.requestDelete(factory.item(for: initialEntry, asset: asset))
    }
    
    func save() -> Bool {
        canSave && actions.save(editedEntry)
    }
    
    private func change(kind: AssetEntryKind) {
        guard kind != entry.kind else { return }
        
        entry.kind = kind
        haptics.selectionChanged()
        
        guard !AssetEntryCategory.choices(for: asset.category, kind: kind).contains(entry.category) else { return }
        entry.category = calculator.defaultCategory(of: kind, for: asset.category, in: entries)
    }
}
