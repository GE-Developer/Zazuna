//
//  AssistantTurnState.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct AssistantTurnState: Codable, Sendable, Equatable {
    var planCallID: String
    var planBody: Data
    var startedAt: Date
    var plan: AssistantPlan?
    var stepBody: Data?
    var stepStartedAt: Date?
    var maps: ContextMaps
    var values: [String: FactValue] = [:]
    var failure: AIFailureCode?
    var describes: [DescribedCard] = []
    var isReview = false
}
