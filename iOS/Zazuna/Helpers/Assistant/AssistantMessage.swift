//
//  AssistantMessage.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct AssistantMessage: Identifiable, Equatable, Sendable {
    var id: UUID
    var chatID: UUID
    var order: Int
    var createdAt: Date
    var payload: AssistantPayload
}
