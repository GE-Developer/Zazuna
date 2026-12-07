//
//  SyncMode.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

enum SyncMode {
    case tracked
    case untracked
    case remote(deleted: Set<SyncKey>)
}
