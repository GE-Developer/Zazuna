//
//  SyncResult.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct SyncResult: Codable, Hashable, Sendable {
    let index: Int
    let status: SyncResultStatus
    let seq: Int64?
    let payload: [String: SyncValue]?
    let stamps: [String: Int64]?
    let deleted: Bool?
    
    enum CodingKeys: String, CodingKey {
        case status, seq, stamps, deleted
        case index = "i"
        case payload = "data"
    }
}
