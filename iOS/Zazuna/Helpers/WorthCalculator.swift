//
//  WorthCalculator.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct WorthCalculator {
    typealias Conversion = TotalsCalculator.Conversion
    
    private let cashCategories: Set<AssetCategory> = [.cash, .deposits]
    private let values = AssetCalculator()
    private let debtTotals = DebtTotals()
    private let goalTotals = GoalTotals()
    
    func worth(
        assets: [Asset],
        debts: [(debt: Debt, left: Decimal)],
        goals: [(goal: Goal, saved: Decimal)],
        balance: Decimal?,
        convert: Conversion
    ) -> Worth {
        let cash = balance == nil ? [] : assets.filter { cashCategories.contains($0.category) }
        let counted = cash.isEmpty ? assets : assets.filter { !cashCategories.contains($0.category) }
        let summary = values.summary(of: counted, convert: convert)
        let borrowed = left(debts, kind: .borrowed, convert: convert)
        
        return Worth(
            net: summary.amount + (balance ?? 0) - borrowed.amount,
            balance: balance,
            assets: summary,
            cash: cash.isEmpty ? nil : values.summary(of: cash, convert: convert),
            borrowed: borrowed,
            lent: left(debts, kind: .lent, convert: convert),
            saved: goalTotals.saved(goals.filter { !$0.goal.isCompleted }, convert: convert),
            unvaluedCount: counted.filter { $0.amount == nil }.count
        )
    }
    
    private func left(_ debts: [(debt: Debt, left: Decimal)], kind: DebtKind, convert: Conversion) -> CostSummary {
        debtTotals.left(debts.filter { $0.debt.kind == kind && $0.left > 0 }, convert: convert)
    }
}
