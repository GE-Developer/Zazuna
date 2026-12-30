//
//  AssistantFollowUps.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

enum AssistantFollowUps {
    private static let chipLimit = 3
    private static let explainedTypes: Set<ShowType> = [.payments, .goals, .debts, .assets, .balance, .outlook, .worth, .signals]
    
    static func specs(for payload: AssistantPayload, next: AssistantPayload?) -> [FollowUpSpec] {
        let isExplained = if case .answer? = next { true } else { false }
        let specs: [FollowUpSpec] = switch payload {
        case .search(let card): search(card)
        case .review(let card): review(card)
        case .show(let card): explainedTypes.contains(card.type) ? [.explain] : []
        default: []
        }
        let shown = isExplained ? specs.filter { $0 != .why && $0 != .explain } : specs
        return Array(shown.prefix(chipLimit))
    }
    
    private static func search(_ card: SearchCard) -> [FollowUpSpec] {
        let query = card.query
        guard card.count > 0 else {
            return [SearchPreset.lastThreeMonths, .allTime].filter { $0 != query.preset }.map { .preset($0) }
        }
        
        let specs: [FollowUpSpec] = switch query.intent {
        case .total, .find: [.group(.category), .group(.month), .group(.place), .previous]
        case .explain: [.group(.place), .group(.month), .previous]
        case .compare: [.why, .group(.category)]
        }
        return specs.filter { $0 != .group(query.group) }
    }
    
    private static func review(_ card: ReviewCard) -> [FollowUpSpec] {
        guard !card.months.isEmpty, let previous = previousMonth(of: card.month) else { return [] }
        return [.review(month: previous)]
    }
    
    private static func previousMonth(of month: String) -> String? {
        let parts = month.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 2 else { return nil }
        
        let index = parts[0] * 12 + parts[1] - 2
        return String(format: "%04d-%02d", index / 12, index % 12 + 1)
    }
}
