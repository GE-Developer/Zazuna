//
//  DebtTotals.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct DebtTotals {
    typealias Conversion = TotalsCalculator.Conversion
    
    func left(_ debts: [(debt: Debt, left: Decimal)], convert: Conversion) -> CostSummary {
        debts.reduce(into: CostSummary()) { summary, item in
            summary.add(converted: convert(item.left, item.debt.currencyCode))
        }
    }
    
    func needPerMonth(_ debts: [(debt: Debt, need: Decimal?)], convert: Conversion) -> Decimal? {
        let needs = debts.compactMap { item in item.need.flatMap { convert($0, item.debt.currencyCode) } }
        return needs.isEmpty ? nil : needs.reduce(0, +)
    }
}
