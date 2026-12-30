//
//  CardItem.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

enum CardItem: Identifiable, Equatable {
    case answer(AnswerCardItem)
    case review(ReviewCardItem)
    case show(ShowCardItem)
    case drafts(DraftsCardItem)
    case change(ChangeCardItem)
    case action(ActionCardItem)
    case deletion(DeletionCardItem)
    case link(LinkItem)
    
    var id: UUID {
        switch self {
        case .answer(let item): item.id
        case .review(let item): item.id
        case .show(let item): item.id
        case .drafts(let item): item.id
        case .change(let item): item.id
        case .action(let item): item.id
        case .deletion(let item): item.id
        case .link(let item): item.id
        }
    }
    
    var hasHeading: Bool {
        if case .drafts = self { return false }
        return true
    }
    
    var summary: String {
        switch self {
        case .answer(let item): item.summary
        case .review(let item): item.summary
        case .show(let item): item.summary
        case .drafts(let item): item.summary
        case .change(let item): item.summary
        case .action(let item): item.summary
        case .deletion(let item): item.summary
        case .link(let item): item.title
        }
    }
}
