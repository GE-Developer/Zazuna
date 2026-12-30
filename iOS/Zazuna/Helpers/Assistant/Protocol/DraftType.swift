//
//  DraftType.swift
//  Zazuna
//
//  Created by GE-Developer
//

enum DraftType: String, Codable, Sendable {
    case spend
    case income
    case subscription
    case bill
    case regularIncome = "regular_income"
    case goalDeposit = "goal_deposit"
    case goalWithdrawal = "goal_withdrawal"
    case newGoal = "new_goal"
    case debt
    case repayment
    case asset
    case ledgerEntry = "ledger_entry"
    case category
    case balance
    
    var categoryKind: CategoryKind? {
        switch self {
        case .spend: .spending
        case .income, .regularIncome: .income
        case .subscription: .subscription
        case .bill: .expense
        case .goalDeposit, .goalWithdrawal, .newGoal, .debt, .repayment, .asset, .ledgerEntry, .category, .balance: nil
        }
    }
}
