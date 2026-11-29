//
//  SpendTotals.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct SpendTotals {
    let month: Date
    let spent: Decimal
    let regular: Decimal
    let slices: [SpendSlice]
    
    var total: Decimal {
        spent + regular
    }
}
