//
//  ReviewMonth.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct ReviewMonth: Sendable, Equatable {
    var start: String
    var income: Decimal = 0
    var outgoing: Decimal = 0
    var setAside: Decimal = 0
    var excludedCount = 0
    var amounts: [ReviewAmount] = []
}

extension ReviewMonth: Codable {
    private enum CodingKeys: String, CodingKey {
        case start
        case income
        case outgoing
        case setAside
        case excludedCount
        case amounts
    }
    
    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        start = try container.decodeIfPresent(String.self, forKey: .start) ?? ""
        income = container.decodeDecimal(forKey: .income) ?? 0
        outgoing = container.decodeDecimal(forKey: .outgoing) ?? 0
        setAside = container.decodeDecimal(forKey: .setAside) ?? 0
        excludedCount = try container.decodeIfPresent(Int.self, forKey: .excludedCount) ?? 0
        amounts = try container.decodeIfPresent([ReviewAmount].self, forKey: .amounts) ?? []
    }
    
    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(start, forKey: .start)
        try container.encodeDecimal(income, forKey: .income)
        try container.encodeDecimal(outgoing, forKey: .outgoing)
        try container.encodeDecimal(setAside, forKey: .setAside)
        try container.encode(excludedCount, forKey: .excludedCount)
        try container.encode(amounts, forKey: .amounts)
    }
}
