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
    
    private(set) var lastAdded: Asset?
    
    private var stored: [Asset] = []
    
    static let shared = AssetStore()
    
    private let stack: CoreDataStack
    private let purchases = PurchaseManager.shared
    
    init(stack: CoreDataStack = .shared) {
        self.stack = stack
        try? reload()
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
        guard let entity = try stack.first(AssetEntity.self, id: asset.id) else { return }
        
        stack.context.delete(entity)
        try stack.save()
        try reload()
    }
    
    func refresh() {
        try? reload()
    }
    
    private func reload() throws {
        stored = try stack
            .fetch(AssetEntity.self, sortedBy: #keyPath(AssetEntity.createdAt))
            .compactMap(\.asset)
    }
}
