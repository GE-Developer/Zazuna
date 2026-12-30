//
//  Decimal + Ext.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

extension Decimal {
    var double: Double {
        NSDecimalNumber(decimal: self).doubleValue
    }
    
    var rounded: Decimal {
        rounded(fractionDigits: 0)
    }
    
    var isWhole: Bool {
        rounded == self
    }
    
    func rounded(fractionDigits: Int) -> Decimal {
        var value = self
        var result = Decimal()
        NSDecimalRound(&result, &value, fractionDigits, .plain)
        return result
    }
    
    func percent(of whole: Decimal) -> Int {
        whole > 0 ? Int((self / whole * 100).rounded.double) : 0
    }
}
