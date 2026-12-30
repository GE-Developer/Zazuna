//
//  MoveDirection.swift
//  Zazuna
//
//  Created by GE-Developer
//

enum MoveDirection: String, Codable, Sendable {
    case deposit
    case withdrawal
    case income
    case expense
    case borrowed
    case lent
    
    var debtKind: DebtKind? {
        DebtKind(rawValue: rawValue)
    }
    
    init(_ kind: DebtKind) {
        switch kind {
        case .borrowed: self = .borrowed
        case .lent: self = .lent
        }
    }
}
