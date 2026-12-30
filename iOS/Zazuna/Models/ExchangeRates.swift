//
//  ExchangeRates.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct ExchangeRates: Codable, Hashable, Sendable {
    let rates: [String: Decimal]
    let updatedAt: Date
    let nextUpdateAt: Date
    
    func convert(_ amount: Decimal, from source: String, to target: String) -> Decimal? {
        guard source != target else { return amount }
        guard let sourceRate = rates[source], let targetRate = rates[target], sourceRate > 0 else { return nil }
        
        return amount * targetRate / sourceRate
    }
}
