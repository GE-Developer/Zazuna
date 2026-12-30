//
//  ChatSummary.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct ChatSummary: Identifiable, Equatable, Sendable {
    var id: UUID
    var title: String
    var createdAt: Date
    var lastActivity: Date
    var isUnseen: Bool
}
