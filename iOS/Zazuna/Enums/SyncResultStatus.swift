//
//  SyncResultStatus.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

enum SyncResultStatus: String, Codable, Sendable {
    case applied
    case partial
    case stale
    case deleted
    case missing
    case invalid
}
