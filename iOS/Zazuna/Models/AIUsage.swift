//
//  AIUsage.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct AIUsage: Decodable, Sendable, Equatable {
    var used: Int
    var limit: Int
    var resetsAt: Date?
    var group: String?
    
    var left: Int {
        max(0, limit - used)
    }
    
    enum CodingKeys: String, CodingKey {
        case used
        case limit
        case resetsAt = "resets_at"
        case group
    }
}
