//
//  SyncOutbox.swift
//  Zazuna
//
//  Created by GE-Developer
//

import CoreData

@MainActor
struct SyncOutbox {
    let context: NSManagedObjectContext
    
    // MARK: - Changes
    
    func state() throws -> SyncStateEntity {
        let request = NSFetchRequest<SyncStateEntity>(entityName: "SyncStateEntity")
        request.fetchLimit = 1
        return try context.fetch(request).first ?? SyncStateEntity(context: context)
    }
    
    func all() throws -> [SyncChangeEntity] {
        try context.fetch(changeRequest(failedOnly: false))
    }
    
    func failed() throws -> [SyncChangeEntity] {
        try context.fetch(changeRequest(failedOnly: true))
    }
    
    func count(failedOnly: Bool = false) throws -> Int {
        try context.count(for: changeRequest(failedOnly: failedOnly))
    }
    
    func rows(for keys: Set<SyncKey>) throws -> [SyncKey: SyncChangeEntity] {
        Dictionary(try records(SyncChangeEntity.self, for: keys)) { _, last in last }
    }
    
    func key(of row: SyncChangeEntity) -> SyncKey? {
        guard let type = row.recordType, let id = row.recordID else { return nil }
        return SyncKey(type: type, id: id)
    }
    
    @discardableResult
    func record(
        _ kind: SyncChangeKind,
        key: SyncKey,
        fields: Set<String>,
        stamp: Int64,
        into existing: SyncChangeEntity?
    ) -> SyncChangeEntity {
        let row = existing ?? SyncChangeEntity(context: context)
        let previous = existing.flatMap { SyncChangeKind(rawValue: $0.kind ?? "") }
        var stamps = existing.map { Self.stamps(of: $0) } ?? [:]
        
        switch (previous, kind) {
        case (_, .delete):
            row.kind = SyncChangeKind.delete.rawValue
            stamps = [:]
        case (.delete?, .patch):
            return row
        case (.insert?, .patch):
            row.kind = SyncChangeKind.insert.rawValue
            fields.forEach { stamps[$0] = stamp }
        case (_, .insert):
            row.kind = SyncChangeKind.insert.rawValue
            row.insertStamp = stamp
            stamps = Dictionary(uniqueKeysWithValues: fields.map { ($0, stamp) })
        case (_, .patch):
            row.kind = SyncChangeKind.patch.rawValue
            fields.forEach { stamps[$0] = stamp }
        }
        
        row.recordType = key.type
        row.recordID = key.id
        row.stamp = max(row.stamp, stamp)
        row.revision += 1
        row.isFailed = false
        Self.setStamps(stamps, of: row)
        return row
    }
    
    // MARK: - Parked rows
    
    func parked() throws -> [SyncParkedEntity] {
        let request = NSFetchRequest<SyncParkedEntity>(entityName: "SyncParkedEntity")
        request.sortDescriptors = [NSSortDescriptor(key: "seq", ascending: true)]
        return try context.fetch(request)
    }
    
    func parkedKeys() throws -> [SyncKey] {
        try parked().compactMap { parked in
            guard let type = parked.recordType, let id = parked.recordID else { return nil }
            return SyncKey(type: type, id: id)
        }
    }
    
    func parked(among keys: Set<SyncKey>) throws -> [SyncParkedEntity] {
        try records(SyncParkedEntity.self, for: keys).map(\.value).sorted { $0.seq < $1.seq }
    }
    
    func park(_ row: SyncRow) throws {
        try unpark(row.key)
        let parked = SyncParkedEntity(context: context)
        parked.recordType = row.entity
        parked.recordID = row.id
        parked.seq = row.seq
        parked.row = try JSONEncoder().encode(row)
    }
    
    func unpark(_ key: SyncKey) throws {
        try records(SyncParkedEntity.self, for: [key]).forEach { context.delete($0.value) }
    }
    
    // MARK: - Tombstones
    
    func tombstones(among keys: Set<SyncKey>) throws -> Set<SyncKey> {
        Set(try records(SyncTombstoneEntity.self, for: keys).map(\.key))
    }
    
    func bury(_ keys: Set<SyncKey>) throws {
        for key in keys.subtracting(try tombstones(among: keys)) {
            let tombstone = SyncTombstoneEntity(context: context)
            tombstone.recordType = key.type
            tombstone.recordID = key.id
        }
    }
    
    func unbury(_ keys: Set<SyncKey>) throws {
        try records(SyncTombstoneEntity.self, for: keys).forEach { context.delete($0.value) }
    }
    
    // MARK: - Stamps
    
    static func stamps(of row: SyncChangeEntity) -> [String: Int64] {
        guard let data = row.stamps?.data(using: .utf8) else { return [:] }
        return (try? JSONDecoder().decode([String: Int64].self, from: data)) ?? [:]
    }
    
    static func setStamps(_ stamps: [String: Int64], of row: SyncChangeEntity) {
        let data = (try? JSONEncoder().encode(stamps)) ?? Data("{}".utf8)
        row.stamps = String(decoding: data, as: UTF8.self)
    }
    
    // MARK: - Fetching
    
    private func changeRequest(failedOnly: Bool) -> NSFetchRequest<SyncChangeEntity> {
        let request = NSFetchRequest<SyncChangeEntity>(entityName: "SyncChangeEntity")
        if failedOnly {
            request.predicate = NSPredicate(format: "isFailed == YES")
        }
        return request
    }
    
    private func records<Record: NSManagedObject>(_ type: Record.Type, for keys: Set<SyncKey>) throws -> [(key: SyncKey, value: Record)] {
        var found: [(key: SyncKey, value: Record)] = []
        
        for (recordType, group) in Dictionary(grouping: keys, by: \.type) {
            let request = NSFetchRequest<Record>(entityName: String(describing: type))
            request.predicate = NSPredicate(format: "recordType == %@ AND recordID IN %@", recordType, group.map { $0.id as NSUUID })
            
            for record in try context.fetch(request) {
                guard let id = record.value(forKey: "recordID") as? UUID else { continue }
                found.append((key: SyncKey(type: recordType, id: id), value: record))
            }
        }
        
        return found
    }
}
