//
//  AssistantMessageRecord.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct AssistantMessageRecord: Equatable, Sendable {
    var id: UUID
    var chatID: UUID
    var order: Int
    var createdAt: Date
    var payload: String
    
    static func isOrdered(_ lhs: AssistantMessageRecord, _ rhs: AssistantMessageRecord) -> Bool {
        (lhs.order, lhs.createdAt, lhs.id.uuidString) < (rhs.order, rhs.createdAt, rhs.id.uuidString)
    }
}
