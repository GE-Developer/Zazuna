//
//  AssistantPayload.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

enum AssistantPayload: Codable, Sendable, Equatable {
    case question(AssistantQuestion)
    case reply(AssistantReplyLine)
    case search(SearchCard)
    case review(ReviewCard)
    case show(ShowCard)
    case drafts(DraftsCard)
    case change(ChangeCard)
    case action(ActionCard)
    case deletion(DeletionCard)
    case link(LinkCard)
    case answer(AssistantAnswer)
    case notice
    
    private enum CodingKeys: String, CodingKey {
        case question
        case reply
        case search
        case review
        case show
        case drafts
        case change
        case action
        case deletion
        case link
        case answer
        case notice
    }
    
    var isQuestion: Bool {
        if case .question = self { return true }
        return false
    }
    
    var isCard: Bool {
        switch self {
        case .search, .review, .show, .drafts, .change, .action, .deletion, .link: true
        case .question, .reply, .answer, .notice: false
        }
    }
    
    var isShown: Bool {
        switch self {
        case .question, .reply, .search, .review, .show, .drafts, .change, .action, .deletion, .link: true
        case .answer(let answer): !answer.points.isEmpty || !answer.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        case .notice: false
        }
    }
    
    var edition: Int? {
        switch self {
        case .search(let card): card.edition
        case .review(let card): card.edition
        case .show(let card): card.edition
        case .question, .reply, .drafts, .change, .action, .deletion, .link, .answer, .notice: nil
        }
    }
    
    init(jsonString: String) {
        self = (try? JSONDecoder().decode(AssistantPayload.self, from: Data(jsonString.utf8))) ?? .notice
    }
    
    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        switch container.allKeys.first {
        case .question: self = .question(try container.decode(AssistantQuestion.self, forKey: .question))
        case .reply: self = .reply(try container.decode(AssistantReplyLine.self, forKey: .reply))
        case .search: self = .search(try container.decode(SearchCard.self, forKey: .search))
        case .review: self = .review(try container.decode(ReviewCard.self, forKey: .review))
        case .show: self = .show(try container.decode(ShowCard.self, forKey: .show))
        case .drafts: self = .drafts(try container.decode(DraftsCard.self, forKey: .drafts))
        case .change: self = .change(try container.decode(ChangeCard.self, forKey: .change))
        case .action: self = .action(try container.decode(ActionCard.self, forKey: .action))
        case .deletion: self = .deletion(try container.decode(DeletionCard.self, forKey: .deletion))
        case .link: self = .link(try container.decode(LinkCard.self, forKey: .link))
        case .answer: self = .answer(try container.decode(AssistantAnswer.self, forKey: .answer))
        case .notice, nil: self = .notice
        }
    }
    
    func jsonString() throws -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        return String(decoding: try encoder.encode(self), as: UTF8.self)
    }
    
    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .question(let question): try container.encode(question, forKey: .question)
        case .reply(let reply): try container.encode(reply, forKey: .reply)
        case .search(let card): try container.encode(card, forKey: .search)
        case .review(let card): try container.encode(card, forKey: .review)
        case .show(let card): try container.encode(card, forKey: .show)
        case .drafts(let card): try container.encode(card, forKey: .drafts)
        case .change(let card): try container.encode(card, forKey: .change)
        case .action(let card): try container.encode(card, forKey: .action)
        case .deletion(let card): try container.encode(card, forKey: .deletion)
        case .link(let card): try container.encode(card, forKey: .link)
        case .answer(let answer): try container.encode(answer, forKey: .answer)
        case .notice: try container.encode([String: String](), forKey: .notice)
        }
    }
}
