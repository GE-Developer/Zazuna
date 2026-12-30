//
//  TargetType.swift
//  Zazuna
//
//  Created by GE-Developer
//

enum TargetType: String, Codable, Sendable {
    case spend
    case income
    case subscription
    case bill
    case regularIncome = "regular_income"
    case goal
    case goalMove = "goal_move"
    case debt
    case repayment
    case asset
    case ledgerEntry = "ledger_entry"
    case category
    case balance
    case imports = "import"
    case settings
}
