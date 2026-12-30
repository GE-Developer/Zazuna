//
//  AssistantTurnRecord.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct AssistantTurnRecord: Equatable, Sendable {
    var id: UUID
    var chatID: UUID
    var phase: AssistantTurnPhase
    var state: AssistantTurnState
    var isUnseen: Bool
    var createdAt: Date
}
