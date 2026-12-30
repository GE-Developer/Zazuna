//
//  CurrencySnapshot.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct CurrencySnapshot: Hashable, Sendable {
    var conversion: TotalsCalculator.Conversion {
        { toBase($0, from: $1) }
    }
    
    var exchange: ConversionCalculator.Exchange {
        { convert($0, from: $1, to: $2) }
    }
    
    let baseCode: String
    let rates: ExchangeRates?
    
    func toBase(_ amount: Decimal, from code: String) -> Decimal? {
        convert(amount, from: code, to: baseCode)
    }
    
    func convert(_ amount: Decimal, from source: String, to target: String) -> Decimal? {
        guard source != target else { return amount }
        return rates?.convert(amount, from: source, to: target)
    }
}
