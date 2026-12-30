//
//  BalanceStep.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct BalanceStep: Identifiable, Hashable {
    var id: UUID { record.id }
    
    let record: BalanceRecord
    let isStart: Bool
    let difference: Decimal?
    let excludedCount: Int
}
