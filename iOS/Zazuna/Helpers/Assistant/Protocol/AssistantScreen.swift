//
//  AssistantScreen.swift
//  Zazuna
//
//  Created by GE-Developer
//

enum AssistantScreen: String, Codable, Sendable {
    case trends
    case subscriptions
    case bills
    case oneTime = "one_time"
    case regularIncome = "regular_income"
    case oneTimeIncome = "one_time_income"
    case goals
    case assets
    case debts
    case lent
    case settings
    case account
    case appearance
    case language
    case currency
    case entryCurrency = "entry_currency"
    case data
    case imports = "import"
    case export
    case paywall
    case categories
    case balance
    case compare
    case newExpense = "new_expense"
    case about
    case privacy
    case terms
    
    init(_ kind: DebtKind) {
        switch kind {
        case .borrowed: self = .debts
        case .lent: self = .lent
        }
    }
}
