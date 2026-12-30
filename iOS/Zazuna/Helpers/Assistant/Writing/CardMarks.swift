//
//  CardMarks.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

enum CardMarks {
    static func marked(_ payload: AssistantPayload, rows: [Int]) -> AssistantPayload {
        guard !rows.isEmpty else { return payload }
        
        switch payload {
        case .drafts(var card):
            for row in rows where card.drafts.indices.contains(row) {
                card.drafts[row] = card.drafts[row].markedDone
            }
            return .drafts(card)
        case .change(let card):
            return .change(card.markedDone)
        case .action(var card):
            for row in rows where card.rows.indices.contains(row) {
                card.rows[row] = card.rows[row].markedDone
            }
            return .action(card)
        case .deletion(var card):
            for row in rows where card.rows.indices.contains(row) {
                card.rows[row] = card.rows[row].markedDone
            }
            return .deletion(card)
        default:
            return payload
        }
    }
    
    static func doneRows(of payload: AssistantPayload) -> [Int] {
        switch payload {
        case .drafts(let card): card.drafts.indices.filter { card.drafts[$0].done }
        case .change(let card): card.done ? [0] : []
        case .action(let card): card.rows.indices.filter { card.rows[$0].done }
        case .deletion(let card): card.rows.indices.filter { card.rows[$0].done }
        default: []
        }
    }
}
