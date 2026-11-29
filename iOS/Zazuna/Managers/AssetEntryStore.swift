//
//  AssetEntryStore.swift
//  Zazuna
//
//  Created by GE-Developer
//

import CoreData

@MainActor
@Observable
final class AssetEntryStore {
    var hasEntries: Bool {
        _ = revision
        if let cachedHasEntries { return cachedHasEntries }
        
        let hasEntries = ((try? stack.count(of: AssetEntryEntity.self)) ?? 0) > 0
        cachedHasEntries = hasEntries
        return hasEntries
    }
    
    private(set) var revision = 0
    private(set) var lastSaved: AssetEntry?
    
    @ObservationIgnored private var cachedStored: [UUID: [AssetEntry]]?
    @ObservationIgnored private var cachedHasEntries: Bool?
    
    private var stored: [UUID: [AssetEntry]] {
        _ = revision
        if let cachedStored { return cachedStored }
        
        let entities = try? stack.fetch(AssetEntryEntity.self, sortedBy: newestFirst)
        let entries = Dictionary(grouping: entities?.compactMap(\.entry) ?? [], by: \.assetID)
        
        cachedStored = entries
        return entries
    }
    
    private var newestFirst: [NSSortDescriptor] {
        [
            NSSortDescriptor(key: #keyPath(AssetEntryEntity.day), ascending: false),
            NSSortDescriptor(key: #keyPath(AssetEntryEntity.createdAt), ascending: false)
        ]
    }
    
    static let shared = AssetEntryStore()
    
    private let stack: CoreDataStack
    private let assetStore: AssetStore
    
    init(stack: CoreDataStack = .shared, assetStore: AssetStore = .shared) {
        self.stack = stack
        self.assetStore = assetStore
        stack.observeChanges { [weak self] in self?.refresh() }
    }
    
    func entries(of assetID: UUID) -> [AssetEntry] {
        guard assetStore.asset(id: assetID) != nil else { return [] }
        return stored[assetID] ?? []
    }
    
    func storedCount(of assetID: UUID) -> Int {
        stored[assetID]?.count ?? 0
    }
    
    func entry(id: UUID) -> AssetEntry? {
        _ = revision
        
        guard
            let entry = (try? stack.first(AssetEntryEntity.self, id: id))?.entry,
            assetStore.asset(id: entry.assetID) != nil
        else { return nil }
        
        return entry
    }
    
    func save(_ entry: AssetEntry) throws {
        guard let asset = try stack.first(AssetEntity.self, id: entry.assetID) else {
            throw CocoaError(.validationMissingMandatoryProperty)
        }
        
        let entity = try stack.first(AssetEntryEntity.self, id: entry.id) ?? AssetEntryEntity(context: stack.context)
        entity.update(from: entry, asset: asset)
        try stack.save()
        lastSaved = entry
        refresh()
    }
    
    func delete(_ entry: AssetEntry) throws {
        guard let entity = try stack.first(AssetEntryEntity.self, id: entry.id) else { return }
        
        stack.context.delete(entity)
        try stack.save()
        refresh()
    }
    
    func refresh() {
        cachedStored = nil
        cachedHasEntries = nil
        revision += 1
    }
}
