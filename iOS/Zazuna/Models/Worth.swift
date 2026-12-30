//
//  Worth.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct Worth: Equatable {
    var excludedCount: Int {
        assets.excludedCount + borrowed.excludedCount
    }
    
    let net: Decimal
    let balance: Decimal?
    let assets: CostSummary
    let cash: CostSummary?
    let borrowed: CostSummary
    let lent: CostSummary
    let saved: CostSummary
    let unvaluedCount: Int
}
