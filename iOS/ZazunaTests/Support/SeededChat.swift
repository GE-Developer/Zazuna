//
//  SeededChat.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation

@MainActor
func seededChat(in store: AssistantStore, messages count: Int = 0, at start: Date = Fixture.moment("2026-12-16", 9)) throws -> (id: UUID, messages: [AssistantMessage]) {
    let chatID = UUID()
    try store.createChat(chatID, title: "Кафе в ноябре", now: start)
    let messages = try (0..<count).map { index in
        try store.append(.question(AssistantQuestion(text: "Вопрос \(index)")), id: UUID(), to: chatID, now: start.addingTimeInterval(TimeInterval(index)))
    }
    return (chatID, messages)
}
