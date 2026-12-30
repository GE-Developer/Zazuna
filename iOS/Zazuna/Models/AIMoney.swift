//
//  AIMoney.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct AIMoney: Decodable, Sendable, Equatable {
    var isAvailable: Bool
    var resetsAt: Date?
    
    enum CodingKeys: String, CodingKey {
        case isAvailable = "available"
        case resetsAt = "resets_at"
    }
}
