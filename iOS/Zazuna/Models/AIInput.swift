//
//  AIInput.swift
//  Zazuna
//
//  Created by GE-Developer
//

struct AIInput: Encodable, Sendable {
    var images: [AIImage]?
    var text: String?
    var history: [AssistantHistoryItem]?
    var overview: String?
}
