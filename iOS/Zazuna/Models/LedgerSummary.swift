//
//  LedgerSummary.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct LedgerSummary: Equatable {
    var income: Decimal = 0
    var expense: Decimal = 0
    
    var excludedCount = 0
    
    var net: Decimal {
        income - expense
    }
    
    func amount(of kind: AssetEntryKind) -> Decimal {
        kind == .income ? income : expense
    }
}
