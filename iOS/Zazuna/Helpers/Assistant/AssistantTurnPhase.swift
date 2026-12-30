//
//  AssistantTurnPhase.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

enum AssistantTurnPhase: String, Sendable {
    case planning
    case searching
    case stepping
    case done
    case planFailed
    case stepFailed
    case stopped
    case notAnswered
}
