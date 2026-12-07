//
//  SyncChangeKind.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

enum SyncChangeKind: String, Codable, Sendable {
    case insert
    case patch
    case delete
}
