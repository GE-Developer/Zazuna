//
//  ConversionCalculator.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct ConversionCalculator {
    typealias Exchange = (_ amount: Decimal, _ source: String, _ target: String) -> Decimal?
    
    func amount(of item: some Convertible, in code: String, exchange: Exchange) -> Decimal? {
        if item.currencyCode == code { return item.amount }
        if item.snapshotCode == code, let amount = item.snapshotAmount { return amount }
        return exchange(item.amount, item.currencyCode, code)
    }
    
    func snapshot(of amount: Decimal, from source: String, to target: String, exchange: Exchange) -> Decimal? {
        source == target ? amount : exchange(amount, source, target)
    }
}
