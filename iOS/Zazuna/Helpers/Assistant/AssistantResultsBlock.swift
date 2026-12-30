//
//  AssistantResultsBlock.swift
//  Zazuna
//
//  Created by GE-Developer
//

struct AssistantResultsBlock: Sendable, Equatable {
    let text: String
    let values: [String: FactValue]
}
