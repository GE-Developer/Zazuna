//
//  AssetActions.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class AssetActions: DeletionActions {
    var assetToShow: Asset?
    
    let changes: ChangeRunner
    let deletion = DeleteRequest<Asset>()
    
    private let store = AssetStore.shared
    private let entryStore = AssetEntryStore.shared
    private let router = AppRouter.shared
    
    init(changes: ChangeRunner = ChangeRunner()) {
        self.changes = changes
    }
    
    func deleteMessage(for asset: Asset) -> String {
        let count = entryStore.storedCount(of: asset.id)
        guard count > 0 else { return String(format: L10n("Assets.Delete.message"), asset.name) }
        
        return String(format: L10n("Assets.Delete.entries"), asset.name, L10n("\(count) Ledger.entries"))
    }
    
    func save(_ asset: Asset) -> Bool {
        changes.run(.success) { try store.save(asset) }
    }
    
    func show(_ asset: Asset) {
        assetToShow = asset
    }
    
    func edit(_ asset: Asset) {
        router.editAsset(asset)
    }
    
    @discardableResult
    func delete(_ asset: Asset) -> Bool {
        defer { entryStore.refresh() }
        return changes.run { try store.delete(asset) }
    }
}
