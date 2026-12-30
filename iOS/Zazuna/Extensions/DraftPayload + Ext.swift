//
//  DraftPayload + Ext.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

extension DraftPayload {
    func isSettled(on spend: Spend) -> Bool {
        applied(to: spend) == spend
    }
    
    func isSettled(on payment: Payment) -> Bool {
        applied(to: payment) == payment
    }
    
    func applied(to spend: Spend) -> Spend {
        var spend = spend
        spend.note = kept(title.nonEmpty, or: spend.note, of: .note) ?? ""
        spend.amount = amount ?? spend.amount
        spend.currencyCode = currency.nonEmpty ?? spend.currencyCode
        spend.day = Calendar.zazuna.date(fromDay: day) ?? spend.day
        spend.categoryID = kept(categoryID, or: spend.categoryID, of: .category)
        return spend
    }
    
    func applied(to payment: Payment) -> Payment {
        var payment = payment
        payment.name = title.nonEmpty ?? payment.name
        payment.purpose = kept(note.nonEmpty, or: payment.purpose, of: .note) ?? ""
        payment.amount = kept(amount, or: payment.amount, of: .amount)
        payment.currencyCode = currency.nonEmpty ?? payment.currencyCode
        payment.firstBillDate = Calendar.zazuna.date(fromDay: day) ?? payment.firstBillDate
        payment.lastBillDate = kept(Calendar.zazuna.date(fromDay: endDay), or: payment.lastBillDate, of: .endDate)
        payment.cycle = cycle ?? payment.cycle
        payment.categoryID = kept(categoryID, or: payment.categoryID, of: .category)
        payment.reminder = reminder ?? payment.reminder
        return payment
    }
    
    func applied(to plan: IncomePlan) -> IncomePlan {
        var plan = plan
        plan.name = title.nonEmpty ?? plan.name
        plan.note = note.nonEmpty ?? plan.note
        plan.amount = amount ?? plan.amount
        plan.currencyCode = currency.nonEmpty ?? plan.currencyCode
        plan.firstDate = Calendar.zazuna.date(fromDay: day) ?? plan.firstDate
        plan.cycle = cycle ?? plan.cycle
        plan.categoryID = categoryID ?? plan.categoryID
        return plan
    }
    
    func applied(to goal: Goal) -> Goal {
        var goal = goal
        goal.name = title.nonEmpty ?? goal.name
        goal.note = note.nonEmpty ?? goal.note
        goal.target = kept(amount, or: goal.target, of: .amount)
        goal.currencyCode = currency.nonEmpty ?? goal.currencyCode
        goal.deadline = kept(Calendar.zazuna.date(fromDay: deadline), or: goal.deadline, of: .deadline)
        return goal
    }
    
    func applied(to move: GoalMove) -> GoalMove {
        var move = move
        move.note = note.nonEmpty ?? move.note
        move.amount = amount ?? move.amount
        move.currencyCode = currency.nonEmpty ?? move.currencyCode
        move.day = Calendar.zazuna.date(fromDay: day) ?? move.day
        return move
    }
    
    func applied(to debt: Debt, isRepaid: Bool = false) -> Debt {
        let keepsMoney = isRepaid && ![nil, debt.currencyCode].contains(currency.nonEmpty)
        var debt = debt
        debt.name = title.nonEmpty ?? debt.name
        debt.note = note.nonEmpty ?? debt.note
        debt.amount = keepsMoney ? debt.amount : amount ?? debt.amount
        debt.currencyCode = keepsMoney ? debt.currencyCode : currency.nonEmpty ?? debt.currencyCode
        debt.dueDate = kept(Calendar.zazuna.date(fromDay: dueDay), or: debt.dueDate, of: .dueDate)
        debt.kind = direction?.debtKind ?? debt.kind
        debt.category = .fitting(code.flatMap { DebtCategory(rawValue: $0) } ?? debt.category, for: debt.kind)
        return debt
    }
    
    func applied(to payment: DebtPayment) -> DebtPayment {
        var payment = payment
        payment.note = note.nonEmpty ?? payment.note
        payment.amount = amount ?? payment.amount
        payment.day = Calendar.zazuna.date(fromDay: day) ?? payment.day
        return payment
    }
    
    func applied(to asset: Asset) -> Asset {
        var asset = asset
        asset.name = title.nonEmpty ?? asset.name
        asset.note = kept(note.nonEmpty, or: asset.note, of: .note) ?? ""
        asset.amount = kept(amount, or: asset.amount, of: .amount)
        asset.currencyCode = currency.nonEmpty ?? asset.currencyCode
        asset.category = code.flatMap { AssetCategory(rawValue: $0) } ?? asset.category
        return asset
    }
    
    func applied(to entry: AssetEntry) -> AssetEntry {
        var entry = entry
        entry.note = note.nonEmpty ?? entry.note
        entry.amount = amount ?? entry.amount
        entry.currencyCode = currency.nonEmpty ?? entry.currencyCode
        entry.day = Calendar.zazuna.date(fromDay: day) ?? entry.day
        entry.category = code.flatMap { AssetEntryCategory(rawValue: $0) } ?? entry.category
        entry.kind = direction.flatMap { AssetEntryKind(rawValue: $0.rawValue) } ?? entry.kind
        return entry
    }
    
    private func kept<Value>(_ new: Value?, or old: Value?, of field: DraftField) -> Value? {
        new ?? (clears.contains(field) ? nil : old)
    }
}
