//
//  SearchGroupLine.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct SearchGroupLine: Sendable, Equatable {
    var key: String
    var label: String
    var total: Decimal
    var count: Int
    var compareTotal: Decimal?
}

extension SearchGroupLine: Codable {
    private enum CodingKeys: String, CodingKey {
        case key
        case label
        case total
        case count
        case compareTotal
    }
    
    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        key = try container.decodeIfPresent(String.self, forKey: .key) ?? ""
        label = try container.decodeIfPresent(String.self, forKey: .label) ?? ""
        total = container.decodeDecimal(forKey: .total) ?? 0
        count = try container.decodeIfPresent(Int.self, forKey: .count) ?? 0
        compareTotal = container.decodeDecimal(forKey: .compareTotal)
    }
    
    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(key, forKey: .key)
        try container.encode(label, forKey: .label)
        try container.encodeDecimal(total, forKey: .total)
        try container.encode(count, forKey: .count)
        try container.encodeDecimal(compareTotal, forKey: .compareTotal)
    }
}
