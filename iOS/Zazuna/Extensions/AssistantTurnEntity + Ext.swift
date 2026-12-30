//
//  AssistantTurnEntity + Ext.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

extension AssistantTurnEntity {
    var record: AssistantTurnRecord? {
        guard
            let id,
            let chatID,
            let phase = AssistantTurnPhase(rawValue: phase ?? ""),
            let state = state.flatMap({ try? JSONDecoder().decode(AssistantTurnState.self, from: Data($0.utf8)) })
        else { return nil }
        
        return AssistantTurnRecord(id: id, chatID: chatID, phase: phase, state: state, isUnseen: isUnseen, createdAt: createdAt ?? .distantPast)
    }
    
    func update(from record: AssistantTurnRecord) throws {
        id = record.id
        chatID = record.chatID
        phase = record.phase.rawValue
        state = try String(decoding: JSONEncoder().encode(record.state), as: UTF8.self)
        isUnseen = record.isUnseen
        createdAt = record.createdAt
    }
}
