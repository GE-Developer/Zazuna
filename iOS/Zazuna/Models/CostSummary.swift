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
    var unpricedCount = 0
    
    @MainActor
    var excludedText: String? {
        guard excludedCount > 0 else { return nil }
        return String(format: L10n("Payments.Cost.excluded"), excludedCount)
    }
    
    @MainActor
    var footerNotes: [String] {
        [excludedText, unpricedText].compactMap(\.self)
    }
    
    @MainActor
    var footerText: String? {
        footerNotes.isEmpty ? nil : footerNotes.joined(separator: "\n")
    }
    
    @MainActor
    private var unpricedText: String? {
        guard unpricedCount > 0 else { return nil }
        return String(format: L10n("Payments.Cost.unpriced"), unpricedCount)
    }
    
    func adding(_ other: CostSummary) -> CostSummary {
        CostSummary(
            amount: amount + other.amount,
            excludedCount: excludedCount + other.excludedCount,
            unpricedCount: unpricedCount + other.unpricedCount
        )
    }
}
