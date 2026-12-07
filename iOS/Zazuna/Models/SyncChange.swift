//
//  SyncChange.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct SyncChange: Codable, Hashable, Sendable {
    let entity: String
    let id: UUID
    let kind: SyncChangeKind
    let stamp: Int64
    let fields: [String: SyncValue]?
    let stamps: [String: Int64]?
    
    var key: SyncKey {
        SyncKey(type: entity, id: id)
    }
}
