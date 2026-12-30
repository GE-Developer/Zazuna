//
//  AssistantMessageEntity + Ext.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

extension AssistantMessageEntity {
    var record: AssistantMessageRecord? {
        guard let id, let chatID = chat?.id, let payload else { return nil }
        return AssistantMessageRecord(id: id, chatID: chatID, order: Int(order), createdAt: createdAt ?? .distantPast, payload: payload)
    }
    
    func update(from message: AssistantMessage, payload: String, chat: AssistantChatEntity) {
        id = message.id
        order = Int64(message.order)
        createdAt = message.createdAt
        self.payload = payload
        self.chat = chat
    }
}
