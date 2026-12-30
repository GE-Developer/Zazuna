//
//  OwnerPerson.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct OwnerPerson: Decodable, Sendable {
    let id: UUID
    let name: String?
    let email: String
    let createdAt: Date
    let plan: OwnerPlan?
    let expiresAt: Date?
    let tokens: Int
    let costUSD: Decimal
    
    enum CodingKeys: String, CodingKey {
        case id
        case name
        case email
        case createdAt = "created_at"
        case plan
        case expiresAt = "expires_at"
        case tokens
        case costUSD = "cost_usd"
    }
}
