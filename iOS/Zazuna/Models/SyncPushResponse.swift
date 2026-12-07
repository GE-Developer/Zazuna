//
//  SyncPushResponse.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct SyncPushResponse: Codable, Hashable, Sendable {
    let epoch: Int64
    let reset: Bool
    let results: [SyncResult]
    let settings: SyncSettingsRow?
    let rejected: [String]
}
