//
//  ActKind.swift
//  Zazuna
//
//  Created by GE-Developer
//

enum ActKind: String, Codable, Sendable {
    case pause
    case resume
    case markPaid = "mark_paid"
    case receive
    case skip
    case unskip
    case complete
    case reopen
    case repeatToday = "repeat"
    case adjustBalance = "adjust_balance"
    case change
}
