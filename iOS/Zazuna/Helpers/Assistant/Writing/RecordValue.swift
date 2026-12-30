//
//  RecordValue.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

enum RecordValue: Hashable {
    case spend(Spend)
    case payment(Payment)
    case plan(IncomePlan)
    case goal(Goal)
    case goalMove(GoalMove)
    case debt(Debt)
    case repayment(DebtPayment)
    case asset(Asset)
    case ledgerEntry(AssetEntry)
    case balanceRecord(BalanceRecord)
    case category(PaymentCategory)
    case paidMark(Decimal?)
}
