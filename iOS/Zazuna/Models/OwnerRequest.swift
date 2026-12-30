//
//  OwnerRequest.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct OwnerRequest: Encodable, Sendable {
    let password: String
    let balanceUSD: Decimal?
    
    enum CodingKeys: String, CodingKey {
        case password
        case balanceUSD = "balance_usd"
    }
}
