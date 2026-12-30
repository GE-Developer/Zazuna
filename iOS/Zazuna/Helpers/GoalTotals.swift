//
//  GoalTotals.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct GoalTotals {
    typealias Conversion = TotalsCalculator.Conversion
    
    func saved(_ goals: [(goal: Goal, saved: Decimal)], convert: Conversion) -> CostSummary {
        goals.reduce(into: CostSummary()) { summary, item in
            summary.add(converted: convert(item.saved, item.goal.currencyCode))
        }
    }
    
    func targets(of goals: [Goal], convert: Conversion) -> Decimal? {
        let targets = goals.map { goal in goal.target.flatMap { convert($0, goal.currencyCode) } }
        guard !targets.isEmpty, !targets.contains(nil) else { return nil }
        return targets.compactMap(\.self).reduce(0, +)
    }
    
    func needPerMonth(_ goals: [(goal: Goal, need: Decimal?)], convert: Conversion) -> Decimal? {
        let needs = goals.compactMap { item in item.need.flatMap { convert($0, item.goal.currencyCode) } }
        return needs.isEmpty ? nil : needs.reduce(0, +)
    }
}
