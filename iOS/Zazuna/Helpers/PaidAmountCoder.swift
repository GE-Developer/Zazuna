//
//  PaidAmountCoder.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct PaidAmountCoder {
    private let locale = Locale(identifier: "en_US_POSIX")
    
    func text(from amounts: [String: Decimal]) -> String {
        amounts
            .sorted { $0.key < $1.key }
            .map { "\($0.key)=\($0.value)" }
            .joined(separator: ";")
    }
    
    func amounts(from text: String) -> [String: Decimal] {
        let pairs = text.split(separator: ";").compactMap { pair -> (String, Decimal)? in
            let parts = pair.split(separator: "=").map(String.init)
            guard parts.count == 2, let amount = Decimal(string: parts[1], locale: locale) else { return nil }
            return (parts[0], amount)
        }
        
        return Dictionary(pairs) { _, last in last }
    }
}
