//
//  ChangeTracker.swift
//  Zazuna
//
//  Created by GE-Developer
//

import CoreData

@MainActor
struct ChangeTracker {
    private struct Change {
        let key: SyncKey
        let kind: SyncChangeKind
        let fields: Set<String>
    }
    
    let clock: SyncClock
    
    private let codec = SyncCodec()
    
    func record(in context: NSManagedObjectContext, mode: SyncMode) throws -> Bool {
        let changes: [Change]
        
        switch mode {
        case .untracked:
            return false
        case .tracked:
            changes = inserts(in: context) + updates(in: context) + deletes(in: context, skipping: [])
        case .remote(let deleted):
            changes = deletes(in: context, skipping: deleted)
        }
        
        guard !changes.isEmpty else { return false }
        
        let outbox = SyncOutbox(context: context)
        let state = try outbox.state()
        let existing = try outbox.rows(for: Set(changes.map(\.key)))
        var last = state.clock
        
        for change in changes.sorted(by: { ($0.key.type, $0.key.id.uuidString) < ($1.key.type, $1.key.id.uuidString) }) {
            last = clock.next(after: last)
            outbox.record(change.kind, key: change.key, fields: change.fields, stamp: last, into: existing[change.key])
        }
        
        state.clock = last
        return true
    }
    
    private func inserts(in context: NSManagedObjectContext) -> [Change] {
        context.insertedObjects.compactMap { object in
            guard let (entity, key) = identity(of: object) else { return nil }
            return Change(key: key, kind: .insert, fields: codec.allKeys(of: object, as: entity))
        }
    }
    
    private func updates(in context: NSManagedObjectContext) -> [Change] {
        context.updatedObjects.compactMap { object in
            guard let (entity, key) = identity(of: object) else { return nil }
            let fields = codec.changedKeys(of: object, as: entity)
            return fields.isEmpty ? nil : Change(key: key, kind: .patch, fields: fields)
        }
    }
    
    private func deletes(in context: NSManagedObjectContext, skipping skipped: Set<SyncKey>) -> [Change] {
        context.deletedObjects.compactMap { object in
            guard let (_, key) = identity(of: object), !skipped.contains(key) else { return nil }
            return Change(key: key, kind: .delete, fields: [])
        }
    }
    
    private func identity(of object: NSManagedObject) -> (SyncEntity, SyncKey)? {
        guard
            let name = object.entity.name,
            let entity = SyncEntity(entityName: name),
            let id = object.value(forKey: "id") as? UUID
        else { return nil }
        
        return (entity, SyncKey(type: entity.rawValue, id: id))
    }
}
