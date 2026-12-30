//
//  AssetEntryActions.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class AssetEntryActions: DeletionActions {
    var entryToShow: AssetEntry?
    
    let changes: ChangeRunner
    let deletion = DeleteRequest<LedgerItem>()
    
    private let store = AssetEntryStore.shared
    private let assetStore = AssetStore.shared
    private let router = AppRouter.shared
    private let currency = CurrencyManager.shared
    private let calculator = AssetLedgerCalculator()
    
    init(changes: ChangeRunner = ChangeRunner()) {
        self.changes = changes
    }
    
    func deleteMessage(for item: LedgerItem) -> String {
        String(format: L10n("Ledger.Delete.message"), item.title)
    }
    
    func save(_ entry: AssetEntry) -> Bool {
        changes.run(.success) { try store.save(entry) }
    }
    
    @discardableResult
    func repeatToday(_ entry: AssetEntry, id: UUID = UUID()) -> Bool {
        guard let asset = assetStore.asset(id: entry.assetID) else { return false }
        
        let copy = calculator.repeated(entry, now: AppDependencies.now, id: id)
        let snapshot = calculator.snapshot(of: copy, assetCode: asset.currencyCode, exchange: currency.exchange)
        return changes.run(.success) { try store.save(snapshot) }
    }
    
    func show(_ item: LedgerItem) {
        entryToShow = item.entry
    }
    
    func edit(_ entry: AssetEntry) {
        router.editEntry(entry)
    }
    
    @discardableResult
    func delete(_ item: LedgerItem) -> Bool {
        changes.run { try store.delete(item.entry) }
    }
}
