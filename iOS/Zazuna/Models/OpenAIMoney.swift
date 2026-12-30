//
//  OpenAIMoney.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct OpenAIMoney: Decodable, Sendable {
    let balanceUSD: Decimal?
    let balanceAt: Date?
    let spentUSD: Decimal?
    let problem: OpenAIProblem?
    let isRefused: Bool
    
    enum CodingKeys: String, CodingKey {
        case balanceUSD = "balance_usd"
        case balanceAt = "balance_at"
        case spentUSD = "spent_usd"
        case problem
        case isRefused = "is_refused"
    }
}
