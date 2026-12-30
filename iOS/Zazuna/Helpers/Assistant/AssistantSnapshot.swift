//
//  AssistantSnapshot.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct AssistantSnapshot: Sendable {
    var today: Date
    var calendar: Calendar
    var locale: Locale
    var language: String
    var name: String?
    var currency: CurrencySnapshot
    var entryCode: String
    var knownCodes: Set<String>
    var categories: [PaymentCategory]
    var categoryNames: [UUID: String]
    var payments: [Payment]
    var plans: [IncomePlan]
    var goals: [Goal]
    var moves: [GoalMove]
    var debts: [Debt]
    var debtPayments: [UUID: [DebtPayment]]
    var assets: [Asset]
    var entries: [UUID: [AssetEntry]]
    var balanceRecords: [BalanceRecord]
    var balance: BalanceState?
    var isBalanceOn: Bool
    var settings: AssistantSettings
    var imports: [ImportRecord]
    var spends: [Spend]
    var incomes: [Spend]
    var chatDrafts: [DraftPayload]
    var postedDrafts: [PostedDrafts] = []
    var isPremium: Bool
    
    var screenGoals: [Goal] {
        savedGoals.map(\.goal)
    }
    
    var savedGoals: [(goal: Goal, saved: Decimal)] {
        let calculator = GoalCalculator(calendar: calendar)
        let moves = Dictionary(grouping: moves, by: \.goalID)
        let saved = Dictionary(goals.map { goal in
            (goal.id, calculator.balance(of: moves[goal.id] ?? [], code: goal.currencyCode, exchange: currency.exchange).saved)
        }) { first, _ in first }
        let ordered = calculator.sorted(goals.filter { !$0.isCompleted }, saved: saved) + calculator.sortedByCompletion(goals.filter(\.isCompleted))
        
        return ordered.map { (goal: $0, saved: saved[$0.id] ?? 0) }
    }
    
    var screenDebts: [Debt] {
        let calculator = DebtCalculator(calendar: calendar)
        let repaid = debtPayments.mapValues { calculator.repaid(by: $0) }
        let closed = debts.filter { isRepaid($0) }
        
        return calculator.sorted(openDebts, repaid: repaid, today: today) + calculator.sortedByRepayment(closed) { debtPayments[$0] ?? [] }
    }
    
    var debtsLeft: [(debt: Debt, left: Decimal)] {
        let calculator = DebtCalculator(calendar: calendar)
        return screenDebts.map { debt in
            (debt: debt, left: calculator.left(of: debt, repaid: calculator.repaid(by: debtPayments[debt.id] ?? [])))
        }
    }
    
    var baseBalance: Decimal? {
        guard isBalanceOn, let balance, let amount = balance.summary?.amount else { return nil }
        return currency.toBase(amount, from: balance.baseCode)
    }
    
    var worth: Worth {
        WorthCalculator().worth(assets: assets, debts: debtsLeft, goals: savedGoals, balance: baseBalance, convert: currency.conversion)
    }
    
    var openDebts: [Debt] {
        debts.filter { !isRepaid($0) }
    }
    
    func openDebts(of kind: DebtKind?) -> [Debt] {
        openDebts.filter { debt in kind.map { debt.kind == $0 } ?? true }
    }
    
    private func isRepaid(_ debt: Debt) -> Bool {
        let calculator = DebtCalculator(calendar: calendar)
        return calculator.isRepaid(debt, repaid: calculator.repaid(by: debtPayments[debt.id] ?? []))
    }
}
