//
//  TargetRef.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

enum TargetRef: Codable, Hashable, Sendable {
    case spend(UUID)
    case income(UUID)
    case payment(UUID)
    case charge(payment: UUID, day: String)
    case plan(UUID)
    case expected(plan: UUID, day: String)
    case goal(UUID)
    case goalMove(UUID)
    case debt(UUID)
    case repayment(UUID)
    case asset(UUID)
    case ledgerEntry(UUID)
    case balanceRecord(UUID)
    case category(UUID)
    
    var opened: TargetRef {
        switch self {
        case .charge(let id, _): .payment(id)
        case .expected(let id, _): .plan(id)
        default: self
        }
    }
}
