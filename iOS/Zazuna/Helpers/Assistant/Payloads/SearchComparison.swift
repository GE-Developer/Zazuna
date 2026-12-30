//
//  SearchComparison.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct SearchComparison: Sendable, Equatable {
    var from: String
    var to: String
    var total: Decimal
}

extension SearchComparison: Codable {
    private enum CodingKeys: String, CodingKey {
        case from
        case to
        case total
    }
    
    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        from = try container.decodeIfPresent(String.self, forKey: .from) ?? ""
        to = try container.decodeIfPresent(String.self, forKey: .to) ?? ""
        total = container.decodeDecimal(forKey: .total) ?? 0
    }
    
    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(from, forKey: .from)
        try container.encode(to, forKey: .to)
        try container.encodeDecimal(total, forKey: .total)
    }
}
