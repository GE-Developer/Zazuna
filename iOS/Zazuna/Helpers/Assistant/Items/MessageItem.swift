//
//  MessageItem.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

enum MessageItem: Identifiable, Equatable {
    case question(QuestionItem)
    case reply(ReplyItem)
    case card(CardItem)
    case words(WordsItem)
    
    var id: UUID {
        switch self {
        case .question(let item): item.id
        case .reply(let item): item.id
        case .card(let item): item.id
        case .words(let item): item.id
        }
    }
}
