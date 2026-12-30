//
//  GoalService.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
struct GoalService {
    private let incomes: SpendStore
    private let goals: GoalStore
    private let moves: GoalMoveStore
    private let exchange: @MainActor (Decimal, String, String) -> Decimal?
    private let calculator = GoalCalculator()
    
    init(
        incomes: SpendStore = .incomes,
        goals: GoalStore = .shared,
        moves: GoalMoveStore = .shared,
        exchange: (@MainActor (Decimal, String, String) -> Decimal?)? = nil
    ) {
        self.incomes = incomes
        self.goals = goals
        self.moves = moves
        self.exchange = exchange ?? { [currency = CurrencyManager.shared] in currency.convert($0, from: $1, to: $2) }
    }
    
    func save(income: Spend, shares: [GoalShare]) throws {
        let editable = Set(goals.activeGoals.map(\.id))
        
        try incomes.save(income) { entity, spend in
            try moves.stage(shares, income: entity, spend: spend, editable: editable) { exchange($0, $1, $2) }
        }
        
        moves.refresh()
    }
    
    func record(_ receipt: Spend, rule splits: [UUID: Decimal]) throws {
        let open = goals.activeGoals.filter { !isReached($0) }
        let shares = calculator.rule(splits, for: receipt.amount, goals: open) { remaining(of: $0, in: receipt.currencyCode) }
        try save(income: receipt, shares: shares)
    }
    
    func remaining(of goal: Goal, in code: String) -> Decimal? {
        calculator.remaining(of: goal, saved: saved(in: goal)).flatMap { amount in
            goal.currencyCode == code ? amount : exchange(amount, goal.currencyCode, code)
        }
    }
    
    func lockedAmount(ofIncome id: UUID) -> Decimal {
        let editable = Set(goals.activeGoals.map(\.id))
        return moves.parts(ofIncome: id).filter { !editable.contains($0.goalID) }.reduce(0) { $0 + $1.amount }
    }
    
    func saved(in goal: Goal) -> Decimal {
        calculator.balance(of: moves.moves(of: goal.id), code: goal.currencyCode) { exchange($0, $1, $2) }.saved
    }
    
    private func isReached(_ goal: Goal) -> Bool {
        calculator.isReached(goal, saved: saved(in: goal))
    }
}
