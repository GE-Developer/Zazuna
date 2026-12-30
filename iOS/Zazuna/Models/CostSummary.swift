//
//  CostSummary.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct CostSummary: Equatable {
    var amount: Decimal = 0
    
    var excludedCount = 0
    
    @MainActor
    var excludedText: String? {
        Self.excludedText(count: excludedCount)
    }
    
    @MainActor
    var footerNotes: [String] {
        [excludedText].compactMap(\.self)
    }
    
    func adding(_ other: CostSummary) -> CostSummary {
        CostSummary(
            amount: amount + other.amount,
            excludedCount: excludedCount + other.excludedCount
        )
    }
    
    mutating func add(converted amount: Decimal?) {
        guard let amount else {
            excludedCount += 1
            return
        }
        
        self.amount += amount
    }
    
    @MainActor
    static func excludedText(count: Int) -> String? {
        count > 0 ? String(format: L10n("Payments.Cost.excluded"), count) : nil
    }
}
