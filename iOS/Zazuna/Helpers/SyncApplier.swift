//
//  SyncApplier.swift
//  Zazuna
//
//  Created by GE-Developer
//

import CoreData

@MainActor
final class SyncApplier {
    private struct Parked {
        let object: SyncParkedEntity
        let row: SyncRow
        let links: [SyncCodec.Link]
    }
    
    private(set) var deleted: Set<SyncKey> = []
    private(set) var didChange = false
    
    private var cache: [SyncKey: NSManagedObject] = [:]
    private var descriptions: [SyncEntity: NSEntityDescription] = [:]
    private var missing: Set<SyncKey> = []
    private var parkedKeys: Set<SyncKey>?
    private var tombstones: [SyncKey: Bool] = [:]
    
    private let context: NSManagedObjectContext
    private let outbox: SyncOutbox
    private let codec = SyncCodec()
    
    init(context: NSManagedObjectContext) {
        self.context = context
        outbox = SyncOutbox(context: context)
    }
    
    func apply(_ rows: [SyncRow]) throws {
        try remember(rows)
        try prefetch(rows)
        let pending = try outbox.rows(for: Set(rows.map(\.key)))
        
        for row in rows where !row.deleted {
            try upsert(row, pending: pending[row.key])
        }
        
        for row in rows where row.deleted {
            try remove(row, pending: pending[row.key])
        }
    }
    
    func upsert(_ row: SyncRow, pending: SyncChangeEntity?) throws {
        guard let (entity, description) = describe(row) else { return }
        
        if let pending, pending.kind == SyncChangeKind.delete.rawValue { return }
        
        try unpark(row.key)
        
        let links = codec.links(in: row.payload, of: description, as: entity)
        let unresolved = links.filter { isMissing($0) }
        
        if unresolved.contains(where: \.isRequired) {
            try park(row)
            return
        }
        
        let target = object(type: row.entity, id: row.id) ?? create(entity, id: row.id, description: description)
        var local = pending.map { SyncOutbox.stamps(of: $0) } ?? [:]
        
        for (key, value) in row.values {
            let remote = row.stamps[key] ?? 0
            if let stamp = local[key], stamp > remote { continue }
            
            codec.apply(value, to: key, of: target, as: entity) { [unowned self] type, id in
                object(type: type, id: id)
            }
            local[key] = nil
        }
        
        if target.isInserted || target.hasChanges {
            didChange = true
        }
        
        if let pending {
            prune(pending, keeping: local)
        }
        
        if !unresolved.isEmpty {
            try park(row)
        }
    }
    
    func remove(_ key: SyncKey) {
        guard let target = object(type: key.type, id: key.id) else { return }
        context.delete(target)
        cache[key] = nil
        missing.insert(key)
        deleted.insert(key)
        didChange = true
    }
    
    func retryParked(among keys: Set<SyncKey>) throws {
        let parked = try parkedRows(among: keys)
        guard !parked.isEmpty else { return }
        
        let pending = try outbox.rows(for: Set(parked.map(\.row.key)))
        
        for item in parked {
            if item.links.contains(where: { $0.isRequired && isGone($0) }) {
                context.delete(item.object)
                parkedKeys?.remove(item.row.key)
                continue
            }
            
            let unresolved = item.links.filter { isUnresolved($0) }
            guard !unresolved.contains(where: \.isRequired) else { continue }
            
            if let existing = object(type: item.row.entity, id: item.row.id) {
                for link in item.links where !unresolved.contains(where: { $0.property == link.property }) {
                    guard existing.value(forKey: link.property) == nil else { continue }
                    codec.relink(link.property, to: object(type: link.type, id: link.id), in: existing)
                    didChange = true
                }
                if unresolved.isEmpty {
                    context.delete(item.object)
                    parkedKeys?.remove(item.row.key)
                }
            } else {
                try upsert(item.row, pending: pending[item.row.key])
            }
        }
    }
    
    // MARK: - Rows
    
    private func remove(_ row: SyncRow, pending: SyncChangeEntity?) throws {
        try unpark(row.key)
        
        if let pending {
            if pending.kind == SyncChangeKind.insert.rawValue, pending.insertStamp > (row.deletedStamp ?? 0) { return }
            context.delete(pending)
        }
        
        remove(row.key)
    }
    
    private func prune(_ pending: SyncChangeEntity, keeping stamps: [String: Int64]) {
        if stamps.isEmpty {
            context.delete(pending)
            return
        }
        
        if pending.kind == SyncChangeKind.insert.rawValue {
            pending.kind = SyncChangeKind.patch.rawValue
        }
        SyncOutbox.setStamps(stamps, of: pending)
    }
    
    // MARK: - Links
    
    private func remember(_ rows: [SyncRow]) throws {
        let parents = rows.filter { row in
            guard let (entity, description) = describe(row) else { return false }
            return SyncSchema.of(description, as: entity).isParent
        }
        let gone = Set(parents.filter(\.deleted).map(\.key))
        let live = Set(parents.filter { !$0.deleted }.map(\.key))
        
        try outbox.bury(gone)
        try outbox.unbury(live)
        gone.forEach { tombstones[$0] = true }
        live.forEach { tombstones[$0] = false }
    }
    
    private func isMissing(_ link: SyncCodec.Link) -> Bool {
        object(type: link.type, id: link.id) == nil
    }
    
    private func isUnresolved(_ link: SyncCodec.Link) -> Bool {
        isMissing(link) && !isBuried(link.key)
    }
    
    private func isGone(_ link: SyncCodec.Link) -> Bool {
        isMissing(link) && isBuried(link.key)
    }
    
    private func isBuried(_ key: SyncKey) -> Bool {
        if let known = tombstones[key] { return known }
        let known = (try? outbox.tombstones(among: [key]).contains(key)) ?? false
        tombstones[key] = known
        return known
    }
    
    // MARK: - Parking
    
    private func park(_ row: SyncRow) throws {
        try outbox.park(row)
        try loadParkedKeys()
        parkedKeys?.insert(row.key)
    }
    
    private func unpark(_ key: SyncKey) throws {
        try loadParkedKeys()
        guard parkedKeys?.contains(key) == true else { return }
        try outbox.unpark(key)
        parkedKeys?.remove(key)
    }
    
    private func loadParkedKeys() throws {
        guard parkedKeys == nil else { return }
        parkedKeys = Set(try outbox.parkedKeys())
    }
    
    private func parkedRows(among keys: Set<SyncKey>) throws -> [Parked] {
        let decoder = JSONDecoder()
        
        return try outbox.parked(among: keys).compactMap { object in
            guard
                let data = object.row,
                let row = Log.sync.attempt("Parked row not read", { try decoder.decode(SyncRow.self, from: data) }),
                let (entity, description) = describe(row)
            else {
                context.delete(object)
                return nil
            }
            
            return Parked(object: object, row: row, links: codec.links(in: row.payload, of: description, as: entity))
        }
    }
    
    // MARK: - Objects
    
    private func prefetch(_ rows: [SyncRow]) throws {
        var ids: [String: Set<UUID>] = [:]
        
        for row in rows {
            ids[row.entity, default: []].insert(row.id)
            
            guard let (entity, description) = describe(row) else { continue }
            
            for link in codec.links(in: row.payload, of: description, as: entity) {
                ids[link.type, default: []].insert(link.id)
            }
        }
        
        for (type, set) in ids {
            guard let entity = SyncEntity(rawValue: type) else { continue }
            let unknown = set.filter { cache[SyncKey(type: type, id: $0)] == nil }
            guard !unknown.isEmpty else { continue }
            
            let request = NSFetchRequest<NSManagedObject>(entityName: entity.entityName)
            request.predicate = NSPredicate(format: "id IN %@", unknown.map { $0 as NSUUID })
            let found = try context.fetch(request)
            
            for object in found {
                guard let id = object.value(forKey: "id") as? UUID else { continue }
                cache[SyncKey(type: type, id: id)] = object
            }
            
            let foundIDs = Set(found.compactMap { $0.value(forKey: "id") as? UUID })
            for id in unknown where !foundIDs.contains(id) {
                missing.insert(SyncKey(type: type, id: id))
            }
        }
    }
    
    private func describe(_ row: SyncRow) -> (SyncEntity, NSEntityDescription)? {
        guard let entity = SyncEntity(rawValue: row.entity) else { return nil }
        if let description = descriptions[entity] { return (entity, description) }
        guard let description = NSEntityDescription.entity(forEntityName: entity.entityName, in: context) else { return nil }
        
        descriptions[entity] = description
        return (entity, description)
    }
    
    private func object(type: String, id: UUID) -> NSManagedObject? {
        let key = SyncKey(type: type, id: id)
        if let cached = cache[key], !cached.isDeleted, cached.managedObjectContext != nil { return cached }
        guard !missing.contains(key), let entity = SyncEntity(rawValue: type) else { return nil }
        
        let request = NSFetchRequest<NSManagedObject>(entityName: entity.entityName)
        request.predicate = NSPredicate(format: "id == %@", id as NSUUID)
        request.fetchLimit = 1
        
        guard let found = (try? context.fetch(request))?.first, !found.isDeleted else {
            missing.insert(key)
            return nil
        }
        
        cache[key] = found
        return found
    }
    
    private func create(_ entity: SyncEntity, id: UUID, description: NSEntityDescription) -> NSManagedObject {
        let object = NSEntityDescription.insertNewObject(forEntityName: description.name ?? entity.entityName, into: context)
        object.setValue(id, forKey: "id")
        let key = SyncKey(type: entity.rawValue, id: id)
        cache[key] = object
        missing.remove(key)
        return object
    }
}
