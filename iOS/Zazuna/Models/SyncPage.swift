//
//  SyncPage.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct SyncPage: Codable, Hashable, Sendable {
    let epoch: Int64
    let reset: Bool
    let rows: [SyncRow]
    let more: Bool
    let settings: SyncSettingsRow?
}
