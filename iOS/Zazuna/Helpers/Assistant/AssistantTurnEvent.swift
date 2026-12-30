//
//  AssistantTurnEvent.swift
//  Zazuna
//
//  Created by GE-Developer
//

enum AssistantTurnEvent: Equatable, Sendable {
    case planArrived
    case toolsDone(needsStep: Bool)
    case stopped
    case retried(AssistantTurnState)
    case newerQuestion
}
