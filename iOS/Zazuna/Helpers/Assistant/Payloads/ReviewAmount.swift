//
//  ReviewAmount.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct ReviewAmount: Sendable, Equatable {
    var kind: CategoryKind
    var categoryID: UUID?
    var amount: Decimal
}

extension ReviewAmount: Codable {
    private enum CodingKeys: String, CodingKey {
        case kind
        case categoryID
        case amount
    }
    
    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        kind = try container.decode(CategoryKind.self, forKey: .kind)
        categoryID = try container.decodeIfPresent(UUID.self, forKey: .categoryID)
        amount = container.decodeDecimal(forKey: .amount) ?? 0
    }
    
    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(kind, forKey: .kind)
        try container.encodeIfPresent(categoryID, forKey: .categoryID)
        try container.encodeDecimal(amount, forKey: .amount)
    }
}
