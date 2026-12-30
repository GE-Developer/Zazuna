//
//  RecordFormView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct RecordFormView: View {
    @Environment(\.dismiss) private var dismiss
    
    let form: RecordForm
    var onSave: @MainActor () -> Void = {}
    
    var body: some View {
        SheetStack { content }
            .environment(\.formSaved, onSave)
    }
}

// MARK: - Builder
extension RecordFormView {
    @ViewBuilder
    private var content: some View {
        switch form {
        case .spend(let spend, let original, let marks):
            SpendFormView(spend: spend, original: original, marks: marks, allowsScan: false)
        case .payment(let payment, let original, let isNew, let marks):
            PaymentFormView(payment: payment, original: original, isNew: isNew, marks: marks, onFinish: { dismiss() })
        case .incomePlan(let plan, let marks):
            IncomePlanFormView(plan: plan, marks: marks)
        case .goal(let goal, let saved, let marks):
            GoalFormView(goal: goal, saved: saved, marks: marks)
        case .goalMove(let move, let original, let marks):
            GoalMoveFormView(move: move, original: original, marks: marks)
        case .debt(let debt, let saved, let marks):
            DebtFormView(debt: debt, saved: saved, marks: marks)
        case .repayment(let payment, let marks):
            DebtPaymentFormView(payment: payment, marks: marks)
        case .asset(let asset, let marks):
            AssetFormView(asset: asset, marks: marks)
        case .ledgerEntry(let entry, let original, let marks):
            AssetEntryFormView(entry: entry, original: original, marks: marks)
        case .balance(let draft, let marks):
            BalanceFormView(draft: draft, marks: marks)
        case .paidAmount(let payment, let date, let amount):
            PaidAmountView(payment: payment, date: date, amount: amount)
                .adaptiveDetents()
        }
    }
}
