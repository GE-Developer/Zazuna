//
//  PendingDeletion.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct PendingDeletion: Identifiable, Equatable, Sendable {
    let id: UUID
    let messageID: UUID
    let rows: [Int]
    let title: String
    let message: String
    let actionTitle: String
}
