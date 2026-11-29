//
//  CurrencyDigits.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct CurrencyDigits {
    static func fractionDigits(of code: String) -> Int {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = code
        return formatter.maximumFractionDigits
    }
}
