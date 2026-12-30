//
//  SyncRow.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct SyncRow: Codable, Hashable, Sendable {
    var payload: [String: SyncValue]
    var stamps: [String: Int64]
    var deleted: Bool
    var deletedStamp: Int64?
    var seq: Int64
    
    var key: SyncKey {
        SyncKey(type: entity, id: id)
    }
    
    var newestStamp: Int64 {
        max(stamps.values.max() ?? 0, deletedStamp ?? 0)
    }
    
    var values: [String: SyncValue] {
        Self.values(payload, stamps: stamps)
    }
    
    let entity: String
    let id: UUID
    
    init(
        entity: String,
        id: UUID,
        payload: [String: SyncValue],
        stamps: [String: Int64],
        deleted: Bool,
        deletedStamp: Int64? = nil,
        seq: Int64
    ) {
        self.entity = entity
        self.id = id
        self.payload = payload
        self.stamps = stamps
        self.deleted = deleted
        self.deletedStamp = deletedStamp
        self.seq = seq
    }
    
    static func values(_ payload: [String: SyncValue], stamps: [String: Int64]) -> [String: SyncValue] {
        var values = payload
        for key in stamps.keys where values[key] == nil {
            values[key] = .null
        }
        return values
    }
    
    enum CodingKeys: String, CodingKey {
        case entity, id, stamps, deleted, seq
        case payload = "data"
        case deletedStamp = "deleted_stamp"
    }
}
