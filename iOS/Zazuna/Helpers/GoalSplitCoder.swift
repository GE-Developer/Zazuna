//
//  GoalSplitCoder.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct GoalSplitCoder {
    func text(from amounts: [String: Decimal]) -> String {
        amounts
            .sorted { $0.key < $1.key }
            .map { "\($0.key)=\($0.value)" }
            .joined(separator: ";")
    }
    
    func amounts(from text: String) -> [String: Decimal] {
        let pairs = text.split(separator: ";").compactMap { pair -> (String, Decimal)? in
            let parts = pair.split(separator: "=").map { String($0) }
            guard parts.count == 2, let amount = Decimal(string: parts[1], locale: .posix) else { return nil }
            return (parts[0], amount)
        }
        
        return Dictionary(pairs) { _, last in last }
    }
}
