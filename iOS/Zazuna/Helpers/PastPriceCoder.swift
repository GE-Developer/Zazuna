//
//  PastPriceCoder.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct PastPriceCoder {
    var calendar = Calendar.zazuna
    
    private let locale = Locale(identifier: "en_US_POSIX")
    
    func text(from prices: [PastPrice]) -> String {
        prices
            .map { "\($0.amount.map { "\($0)" } ?? "")/\(calendar.dayString(from: $0.end))" }
            .joined(separator: ";")
    }
    
    func prices(from text: String) -> [PastPrice] {
        text.split(separator: ";").compactMap { price in
            let parts = price.split(separator: "/", omittingEmptySubsequences: false).map(String.init)
            guard parts.count == 2, let end = calendar.date(fromDay: parts[1]) else { return nil }
            
            let amount = Decimal(string: parts[0], locale: locale)
            guard amount != nil || parts[0].isEmpty else { return nil }
            
            return PastPrice(amount: amount, end: end)
        }
    }
}
