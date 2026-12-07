//
//  SyncRow.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct SyncRow: Codable, Hashable, Sendable {
    let entity: String
    let id: UUID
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
