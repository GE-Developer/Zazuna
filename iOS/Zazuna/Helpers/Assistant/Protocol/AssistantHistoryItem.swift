//
//  AssistantHistoryItem.swift
//  Zazuna
//
//  Created by GE-Developer
//

struct AssistantHistoryItem: Encodable, Sendable, Equatable {
    let role: HistoryRole
    let text: String
}
