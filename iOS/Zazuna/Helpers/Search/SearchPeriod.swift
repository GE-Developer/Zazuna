//
//  SearchPeriod.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct SearchPeriod: Sendable, Equatable {
    var isIncomeOnly: Bool {
        !records.isEmpty && records.allSatisfy { $0.kind == .income }
    }
    
    var side: [SearchRecord] {
        side(income: isIncomeOnly)
    }
    
    var earned: Decimal {
        total(income: true)
    }
    
    var total: Decimal {
        total(income: isIncomeOnly)
    }
    
    let from: Date
    let to: Date
    let records: [SearchRecord]
    
    func isIncome(for kinds: [CategoryKind]) -> Bool {
        records.isEmpty ? kinds == [.income] : isIncomeOnly
    }
    
    func side(income: Bool) -> [SearchRecord] {
        records.filter { ($0.kind == .income) == income }
    }
    
    func total(income: Bool) -> Decimal {
        side(income: income).reduce(0) { $0 + ($1.base ?? 0) }
    }
}
