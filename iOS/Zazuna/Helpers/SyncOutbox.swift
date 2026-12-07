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
    
    func state() throws -> SyncStateEntity {
        let request = NSFetchRequest<SyncStateEntity>(entityName: "SyncStateEntity")
        request.fetchLimit = 1
        return try context.fetch(request).first ?? SyncStateEntity(context: context)
    }
    
    func all() throws -> [SyncChangeEntity] {
        try context.fetch(NSFetchRequest<SyncChangeEntity>(entityName: "SyncChangeEntity"))
    }
    
    func count(failedOnly: Bool = false) throws -> Int {
        let request = NSFetchRequest<SyncChangeEntity>(entityName: "SyncChangeEntity")
        if failedOnly {
            request.predicate = NSPredicate(format: "isFailed == YES")
        }
        return try context.count(for: request)
    }
    
    func rows(for keys: Set<SyncKey>) throws -> [SyncKey: SyncChangeEntity] {
        guard !keys.isEmpty else { return [:] }
        
        let request = NSFetchRequest<SyncChangeEntity>(entityName: "SyncChangeEntity")
        request.predicate = NSPredicate(format: "recordID IN %@", keys.map { $0.id as NSUUID })
        
        var rows: [SyncKey: SyncChangeEntity] = [:]
        for row in try context.fetch(request) {
            guard let key = key(of: row), keys.contains(key) else { continue }
            rows[key] = row
        }
        return rows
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
    
    func parked() throws -> [SyncParkedEntity] {
        let request = NSFetchRequest<SyncParkedEntity>(entityName: "SyncParkedEntity")
        request.sortDescriptors = [NSSortDescriptor(key: "seq", ascending: true)]
        return try context.fetch(request)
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
        let request = NSFetchRequest<SyncParkedEntity>(entityName: "SyncParkedEntity")
        request.predicate = NSPredicate(format: "recordType == %@ AND recordID == %@", key.type, key.id as NSUUID)
        try context.fetch(request).forEach(context.delete)
    }
    
    func key(of row: SyncChangeEntity) -> SyncKey? {
        guard let type = row.recordType, let id = row.recordID else { return nil }
        return SyncKey(type: type, id: id)
    }
    
    static func stamps(of row: SyncChangeEntity) -> [String: Int64] {
        guard let data = row.stamps?.data(using: .utf8) else { return [:] }
        return (try? JSONDecoder().decode([String: Int64].self, from: data)) ?? [:]
    }
    
    static func setStamps(_ stamps: [String: Int64], of row: SyncChangeEntity) {
        let data = (try? JSONEncoder().encode(stamps)) ?? Data("{}".utf8)
        row.stamps = String(decoding: data, as: UTF8.self)
    }
}
