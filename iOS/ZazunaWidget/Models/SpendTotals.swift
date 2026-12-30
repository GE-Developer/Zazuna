//
//  SpendTotals.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct SpendTotals {
    var total: Decimal {
        spent + regular
    }
    
    let month: Date
    let spent: Decimal
    let regular: Decimal
    let slices: [SpendSlice]
}
