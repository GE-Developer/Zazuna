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
    
    var knownDeleted: Set<SyncKey> = []
    
    private(set) var deleted: Set<SyncKey> = []
    private(set) var didChange = false
    
    private var cache: [SyncKey: NSManagedObject] = [:]
    private var missing: Set<SyncKey> = []
    private var parkedKeys: Set<SyncKey>?
    
    private let context: NSManagedObjectContext
    private let outbox: SyncOutbox
    private let codec = SyncCodec()
    
    init(context: NSManagedObjectContext) {
        self.context = context
        outbox = SyncOutbox(context: context)
    }
    
    func apply(_ rows: [SyncRow]) throws {
        try prefetch(rows)
        let pending = try outbox.rows(for: Set(rows.map(\.key)))
        
        for row in rows where !row.deleted {
            try upsert(row, pending: pending[row.key])
        }
        
        let tombstones = rows.filter(\.deleted)
        guard !tombstones.isEmpty else { return }
        
        var parked = try parkedRows()
        for row in tombstones {
            try remove(row, pending: pending[row.key], parked: &parked)
        }
    }
    
    func upsert(_ row: SyncRow, pending: SyncChangeEntity?) throws {
        guard
            let entity = SyncEntity(rawValue: row.entity),
            let description = NSEntityDescription.entity(forEntityName: entity.entityName, in: context)
        else { return }
        
        if let pending, pending.kind == SyncChangeKind.delete.rawValue { return }
        
        try unpark(row.key)
        
        let links = codec.links(in: row.payload, of: description, as: entity)
        let unresolved = links.filter { isUnresolved($0) }
        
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
    
    func retryParked() throws {
        let parked = try parkedRows()
        guard !parked.isEmpty else { return }
        
        let pending = try outbox.rows(for: Set(parked.map(\.row.key)))
        
        for item in parked {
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
    
    private func isUnresolved(_ link: SyncCodec.Link) -> Bool {
        let key = SyncKey(type: link.type, id: link.id)
        return object(type: link.type, id: link.id) == nil && !knownDeleted.contains(key)
    }
    
    private func remove(_ row: SyncRow, pending: SyncChangeEntity?, parked: inout [Parked]) throws {
        try unpark(row.key)
        
        parked.removeAll { item in
            let pointsHere = item.links.contains { $0.type == row.entity && $0.id == row.id }
            guard pointsHere else { return false }
            
            let isRequired = item.links.contains { $0.isRequired && $0.type == row.entity && $0.id == row.id }
            guard isRequired || object(type: item.row.entity, id: item.row.id) != nil else { return false }
            
            context.delete(item.object)
            parkedKeys?.remove(item.row.key)
            return true
        }
        
        if let pending {
            if pending.kind == SyncChangeKind.insert.rawValue, pending.insertStamp > (row.deletedStamp ?? 0) { return }
            context.delete(pending)
        }
        
        remove(row.key)
    }
    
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
        parkedKeys = Set(try outbox.parked().compactMap { parked in
            guard let type = parked.recordType, let id = parked.recordID else { return nil }
            return SyncKey(type: type, id: id)
        })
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
    
    private func parkedRows() throws -> [Parked] {
        let decoder = JSONDecoder()
        
        return try outbox.parked().compactMap { object in
            guard
                let data = object.row,
                let row = try? decoder.decode(SyncRow.self, from: data),
                let entity = SyncEntity(rawValue: row.entity),
                let description = NSEntityDescription.entity(forEntityName: entity.entityName, in: context)
            else {
                context.delete(object)
                return nil
            }
            
            return Parked(object: object, row: row, links: codec.links(in: row.payload, of: description, as: entity))
        }
    }
    
    private func prefetch(_ rows: [SyncRow]) throws {
        var ids: [String: Set<UUID>] = [:]
        
        for row in rows {
            ids[row.entity, default: []].insert(row.id)
            
            guard
                let entity = SyncEntity(rawValue: row.entity),
                let description = NSEntityDescription.entity(forEntityName: entity.entityName, in: context)
            else { continue }
            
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
