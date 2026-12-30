//
//  PendingChange.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct PendingChange: Equatable, Sendable {
    let messageID: UUID
    let rows: [Int]
    let needsNotifications: Bool
}
