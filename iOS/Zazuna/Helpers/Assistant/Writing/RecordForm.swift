//
//  RecordForm.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

enum RecordForm: Equatable {
    case spend(Spend, original: Spend?, marks: Set<AIField>)
    case payment(Payment, original: Payment?, isNew: Bool, marks: Set<AIField>)
    case incomePlan(IncomePlan, marks: Set<AIField>)
    case goal(Goal, saved: Decimal?, marks: Set<AIField>)
    case goalMove(GoalMove, original: GoalMove?, marks: Set<AIField>)
    case debt(Debt, saved: Decimal?, marks: Set<AIField>)
    case repayment(DebtPayment, marks: Set<AIField>)
    case asset(Asset, marks: Set<AIField>)
    case ledgerEntry(AssetEntry, original: AssetEntry?, marks: Set<AIField>)
    case balance(BalanceDraft, marks: Set<AIField>)
    case paidAmount(Payment, date: Date, amount: Decimal?)
}
