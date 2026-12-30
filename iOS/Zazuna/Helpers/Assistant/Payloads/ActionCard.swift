//
//  ActionCard.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct ActionCard: Sendable, Equatable {
    var action: ActKind
    var rows: [WriteTarget] = []
    var amount: Decimal?
    var currencyCode: String?
    var isBulk = false
    var isNarrowed = false
    var isEvery = false
    var day: String?
    var query: SearchQuery?
    var proposal: DraftPayload?
    var excluded: [Int] = []
    var total: Int?
}

extension ActionCard: Codable {
    private enum CodingKeys: String, CodingKey {
        case action
        case rows
        case amount
        case currencyCode
        case isBulk
        case isNarrowed
        case isEvery
        case day
        case query
        case proposal
        case excluded
        case total
    }
    
    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        action = try container.decode(ActKind.self, forKey: .action)
        rows = try container.decodeIfPresent([WriteTarget].self, forKey: .rows) ?? []
        amount = container.decodeDecimal(forKey: .amount)
        currencyCode = try container.decodeIfPresent(String.self, forKey: .currencyCode)
        isBulk = try container.decodeIfPresent(Bool.self, forKey: .isBulk) ?? false
        isNarrowed = try container.decodeIfPresent(Bool.self, forKey: .isNarrowed) ?? false
        isEvery = try container.decodeIfPresent(Bool.self, forKey: .isEvery) ?? false
        day = try container.decodeIfPresent(String.self, forKey: .day)
        query = try container.decodeIfPresent(SearchQuery.self, forKey: .query)
        proposal = try container.decodeIfPresent(DraftPayload.self, forKey: .proposal)
        excluded = try container.decodeIfPresent([Int].self, forKey: .excluded) ?? []
        total = try container.decodeIfPresent(Int.self, forKey: .total)
    }
    
    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(action, forKey: .action)
        try container.encode(rows, forKey: .rows)
        try container.encodeDecimal(amount, forKey: .amount)
        try container.encodeIfPresent(currencyCode, forKey: .currencyCode)
        try container.encode(isBulk, forKey: .isBulk)
        try container.encode(isNarrowed, forKey: .isNarrowed)
        try container.encode(isEvery, forKey: .isEvery)
        try container.encodeIfPresent(day, forKey: .day)
        try container.encodeIfPresent(query, forKey: .query)
        try container.encodeIfPresent(proposal, forKey: .proposal)
        try container.encode(excluded, forKey: .excluded)
        try container.encodeIfPresent(total, forKey: .total)
    }
}
