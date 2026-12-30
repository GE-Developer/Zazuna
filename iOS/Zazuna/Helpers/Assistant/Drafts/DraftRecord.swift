//
//  DraftRecord.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

enum DraftRecord: Equatable, Sendable {
    case spend(Spend)
    case payment(Payment)
    case incomePlan(IncomePlan)
    case goal(Goal, saved: Decimal?)
    case goalMove(GoalMove)
    case debt(Debt, saved: Decimal?)
    case repayment(DebtPayment)
    case asset(Asset)
    case ledgerEntry(AssetEntry)
    case category(name: String, kind: CategoryKind)
    
    var id: UUID? {
        switch self {
        case .spend(let spend): spend.id
        case .payment(let payment): payment.id
        case .incomePlan(let plan): plan.id
        case .goal(let goal, _): goal.id
        case .goalMove(let move): move.id
        case .debt(let debt, _): debt.id
        case .repayment(let payment): payment.id
        case .asset(let asset): asset.id
        case .ledgerEntry(let entry): entry.id
        case .category: nil
        }
    }
}
