//
//  AssistantChatEntity + Ext.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

extension AssistantChatEntity {
    var summary: ChatSummary? {
        guard let id, let createdAt else { return nil }
        return ChatSummary(id: id, title: title ?? "", createdAt: createdAt, lastActivity: createdAt, isUnseen: false)
    }
    
    func update(id: UUID, title: String, createdAt: Date) {
        self.id = id
        self.title = title
        self.createdAt = createdAt
    }
}
