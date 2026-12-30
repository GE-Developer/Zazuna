//
//  AssetStore.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class AssetStore {
    var assets: [Asset] {
        PremiumRules.available(stored, limit: PremiumRules.freeAssets, isPremium: purchases.isPremium)
    }
    
    var lockedAssets: [Asset] {
        Array(stored.dropFirst(assets.count))
    }
    
    var canAdd: Bool {
        PremiumRules.canAddAsset(to: assets.count, isPremium: purchases.isPremium)
    }
    
    private(set) var lastAdded: Asset?
    private(set) var revision = 0
    
    private var stored: [Asset] = []
    
    private let stack: CoreDataStack
    private let purchases: PurchaseManager
    
    init(stack: CoreDataStack = .shared, purchases: PurchaseManager = .shared) {
        self.stack = stack
        self.purchases = purchases
        refresh()
        stack.observeChanges { [weak self] in self?.refresh() }
    }
    
    func asset(id: UUID) -> Asset? {
        assets.first { $0.id == id }
    }
    
    func save(_ asset: Asset) throws {
        let existing = try stack.first(AssetEntity.self, id: asset.id)
        let entity = existing ?? AssetEntity(context: stack.context)
        
        entity.update(from: asset)
        try stack.save()
        try reload()
        
        if existing == nil {
            lastAdded = asset
        }
    }
    
    func delete(_ asset: Asset) throws {
        guard try stack.delete(AssetEntity.self, id: asset.id) else { return }
        try reload()
    }
    
    func refresh() {
        Log.store.attempt("Assets not loaded") { try reload() }
    }
    
    private func reload() throws {
        stored = try stack
            .fetch(AssetEntity.self, sortedBy: #keyPath(AssetEntity.createdAt))
            .compactMap(\.asset)
        revision += 1
    }
}

// MARK: - Shared
extension AssetStore {
    static var shared: AssetStore {
        AppDependencies.scoped?.assets ?? live
    }
    
    private static let live = AssetStore()
}
