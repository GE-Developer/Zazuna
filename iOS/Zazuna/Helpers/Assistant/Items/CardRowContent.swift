//
//  CardRowContent.swift
//  Zazuna
//
//  Created by GE-Developer
//

indirect enum CardRowContent: Equatable {
    case spend(SpendItem)
    case payment(PaymentItem, subtitle: String?)
    case plan(IncomePlanItem)
    case expected(ExpectedItem)
    case goal(GoalItem)
    case goalMove(GoalMoveItem)
    case debt(DebtItem)
    case repayment(DebtPaymentItem, color: ShareColor)
    case asset(AssetItem)
    case ledgerEntry(LedgerItem)
    case balance(BalanceRowItem)
    case category(PaymentCategory, title: String, kind: String)
    case charge(date: String, number: String, amount: MoneyStrings)
    case receipt(IncomeStatus, date: String, title: String, amount: MoneyStrings, isOverdue: Bool)
    case value(title: String, value: String)
    case record(title: String, subtitle: String)
    case locked(CardRowContent, kind: LockedKind)
    case deleted(title: String)
}
