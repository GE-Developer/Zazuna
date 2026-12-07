//
//  SyncStatus.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

enum SyncStatus: Equatable, Sendable {
    case saved
    case saving
    case waiting
    case failed
    case updateRequired
}
