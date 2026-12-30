//
//  BalanceSummary.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct BalanceSummary: Equatable {
    var isApproximate: Bool {
        excludedCount > 0
    }
    
    let amount: Decimal?
    let excludedCount: Int
}
