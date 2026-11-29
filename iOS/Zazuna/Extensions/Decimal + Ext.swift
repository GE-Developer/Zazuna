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
        var value = self
        var result = Decimal()
        NSDecimalRound(&result, &value, 0, .plain)
        return result
    }
    
    var isWhole: Bool {
        rounded == self
    }
}
