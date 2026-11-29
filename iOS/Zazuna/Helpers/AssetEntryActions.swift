//
//  AssetEntryActions.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class AssetEntryActions {
    var entryToShow: AssetEntry?
    
    let changes = ChangeRunner()
    let deletion = DeleteRequest<LedgerItem>()
    
    private let store = AssetEntryStore.shared
    private let assetStore = AssetStore.shared
    private let currency = CurrencyManager.shared
    private let calculator = AssetLedgerCalculator()
    
    func deleteMessage(for item: LedgerItem) -> String {
        String(format: L10n("Ledger.Delete.message"), item.title)
    }
    
    func save(_ entry: AssetEntry) -> Bool {
        changes.run(.success) { try store.save(entry) }
    }
    
    func repeatToday(_ entry: AssetEntry) {
        guard let asset = assetStore.asset(id: entry.assetID) else { return }
        
        let copy = calculator.repeated(entry, now: .now)
        let snapshot = calculator.snapshot(of: copy, assetCode: asset.currencyCode, exchange: currency.convert)
        changes.run(.success) { try store.save(snapshot) }
    }
    
    func show(_ item: LedgerItem) {
        entryToShow = item.entry
    }
    
    func requestDelete(_ item: LedgerItem) {
        deletion.request(item)
    }
    
    func delete(_ item: LedgerItem) {
        changes.run { try store.delete(item.entry) }
    }
}
