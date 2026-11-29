//
//  GoalBalance.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct GoalBalance: Hashable {
    var deposited: Decimal = 0
    var withdrawn: Decimal = 0
    var excludedCount = 0
    
    var saved: Decimal {
        deposited - withdrawn
    }
}
