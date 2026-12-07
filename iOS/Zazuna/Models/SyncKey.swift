//
//  SyncKey.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct SyncKey: Hashable, Sendable {
    let type: String
    let id: UUID
}
