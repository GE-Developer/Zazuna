//
//  OwnerReport.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct OwnerReport: Decodable, Sendable {
    let people: [OwnerPerson]
    let peopleCount: Int
    let subscribedCount: Int
    let tokens: Int
    let costUSD: Decimal
    let openAI: OpenAIMoney
    
    enum CodingKeys: String, CodingKey {
        case people
        case peopleCount = "people_count"
        case subscribedCount = "subscribed_count"
        case tokens
        case costUSD = "cost_usd"
        case openAI = "openai"
    }
}
