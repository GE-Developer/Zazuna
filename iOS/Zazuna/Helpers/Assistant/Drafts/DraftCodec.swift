//
//  DraftCodec.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

enum DraftCodec {
    static func payload(_ item: DraftItem, calendar: Calendar) -> DraftPayload {
        var payload = DraftPayload(
            id: item.id,
            type: item.type,
            marks: AIField.allCases.filter { item.marks.contains($0) },
            duplicate: item.duplicate,
            needsGoal: item.needsGoal
        )
        
        switch item.record {
        case .spend(let spend):
            payload.title = spend.note
            payload.amount = spend.amount > 0 ? spend.amount : nil
            payload.currency = spend.currencyCode
            payload.day = calendar.dayString(from: spend.day)
            payload.categoryID = spend.categoryID
        case .payment(let payment):
            payload.title = payment.name
            payload.note = payment.purpose
            payload.amount = payment.amount
            payload.currency = payment.currencyCode
            payload.day = calendar.dayString(from: payment.firstBillDate)
            payload.endDay = payment.lastBillDate.map { calendar.dayString(from: $0) } ?? ""
            payload.cycle = payment.cycle
            payload.categoryID = payment.categoryID
            payload.reminder = payment.reminder == .none ? nil : payment.reminder
        case .incomePlan(let plan):
            payload.title = plan.name
            payload.note = plan.note
            payload.amount = plan.amount
            payload.currency = plan.currencyCode
            payload.day = calendar.dayString(from: plan.firstDate)
            payload.cycle = plan.cycle
            payload.categoryID = plan.categoryID
        case .goal(let goal, let saved):
            payload.title = goal.name
            payload.note = goal.note
            payload.amount = goal.target
            payload.saved = saved
            payload.currency = goal.currencyCode
            payload.deadline = goal.deadline.map { calendar.dayString(from: $0) } ?? ""
        case .goalMove(let move):
            payload.note = move.note
            payload.amount = move.amount > 0 ? move.amount : nil
            payload.currency = move.currencyCode
            payload.day = calendar.dayString(from: move.day)
            payload.goalID = item.needsGoal ? nil : move.goalID
            payload.direction = move.kind == .withdrawal ? .withdrawal : .deposit
        case .debt(let debt, let saved):
            payload.title = debt.name
            payload.note = debt.note
            payload.amount = debt.amount > 0 ? debt.amount : nil
            payload.saved = saved
            payload.currency = debt.currencyCode
            payload.dueDay = debt.dueDate.map { calendar.dayString(from: $0) } ?? ""
            payload.code = debt.category.rawValue
            payload.direction = MoveDirection(debt.kind)
        case .repayment(let repayment):
            payload.note = repayment.note
            payload.amount = repayment.amount > 0 ? repayment.amount : nil
            payload.currency = repayment.currencyCode
            payload.day = calendar.dayString(from: repayment.day)
            payload.debtID = repayment.debtID
        case .asset(let asset):
            payload.title = asset.name
            payload.note = asset.note
            payload.amount = asset.amount
            payload.currency = asset.currencyCode
            payload.code = asset.category.rawValue
        case .ledgerEntry(let entry):
            payload.note = entry.note
            payload.amount = entry.amount > 0 ? entry.amount : nil
            payload.currency = entry.currencyCode
            payload.day = calendar.dayString(from: entry.day)
            payload.assetID = entry.assetID
            payload.code = entry.category.rawValue
            payload.direction = entry.kind == .income ? .income : .expense
        case .category(let name, let kind):
            payload.title = name
            payload.code = kind.rawValue
        }
        return payload
    }
    
    static func payload(of ref: TargetRef, snapshot: AssistantSnapshot) -> DraftPayload? {
        let stored: (type: DraftType, record: DraftRecord)? = switch ref {
        case .spend(let id):
            snapshot.spends.first { $0.id == id }.map { (.spend, .spend($0)) }
        case .income(let id):
            snapshot.incomes.first { $0.id == id }.map { (.income, .spend($0)) }
        case .payment(let id):
            snapshot.payments.first { $0.id == id }.map { ($0.kind == .subscription ? .subscription : .bill, .payment($0)) }
        case .plan(let id):
            snapshot.plans.first { $0.id == id }.map { (.regularIncome, .incomePlan($0)) }
        case .goal(let id):
            snapshot.goals.first { $0.id == id }.map { (.newGoal, .goal($0, saved: nil)) }
        case .goalMove(let id):
            snapshot.moves.first { $0.id == id }.map { ($0.kind == .withdrawal ? .goalWithdrawal : .goalDeposit, .goalMove($0)) }
        case .debt(let id):
            snapshot.debts.first { $0.id == id }.map { (.debt, .debt($0, saved: nil)) }
        case .repayment(let id):
            snapshot.debtPayments.values.joined().first { $0.id == id }.map { (.repayment, .repayment($0)) }
        case .asset(let id):
            snapshot.assets.first { $0.id == id }.map { (.asset, .asset($0)) }
        case .ledgerEntry(let id):
            snapshot.entries.values.joined().first { $0.id == id }.map { (.ledgerEntry, .ledgerEntry($0)) }
        case .charge, .expected, .balanceRecord, .category:
            nil
        }
        return stored.map { payload(DraftItem(type: $0.type, record: $0.record, marks: []), calendar: snapshot.calendar) }
    }
    
    static func record(_ payload: DraftPayload, lists: AssistantLists) -> DraftRecord? {
        let calendar = lists.calendar
        let day = calendar.date(fromDay: payload.day) ?? calendar.startOfDay(for: lists.today)
        let code = payload.currency.nonEmpty ?? lists.entryCode
        
        switch payload.type {
        case .spend, .income:
            let kind: JournalKind = payload.type == .income ? .income : .spending
            return .spend(Spend(
                id: payload.id,
                kind: kind,
                amount: payload.amount ?? 0,
                currencyCode: code,
                day: day,
                categoryID: categoryID(payload.categoryID, kind: kind.categoryKind, lists: lists),
                note: payload.title,
                createdAt: lists.today
            ))
        case .subscription, .bill:
            let kind: PaymentKind = payload.type == .subscription ? .subscription : .expense
            let payment = Payment(
                id: payload.id,
                kind: kind,
                name: payload.title,
                purpose: payload.note,
                amount: payload.amount,
                currencyCode: code,
                cycle: payload.cycle ?? .monthly,
                firstBillDate: day,
                lastBillDate: calendar.date(fromDay: payload.endDay),
                categoryID: categoryID(payload.categoryID, kind: CategoryKind(kind), lists: lists),
                reminder: payload.reminder ?? .none,
                createdAt: lists.today
            )
            return .payment(DraftDecorator.preset(payment, lists: lists))
        case .regularIncome:
            return .incomePlan(IncomePlan(
                id: payload.id,
                name: payload.title,
                amount: payload.amount,
                currencyCode: code,
                cycle: payload.cycle ?? .monthly,
                firstDate: day,
                categoryID: categoryID(payload.categoryID, kind: .income, lists: lists),
                note: payload.note,
                createdAt: lists.today
            ))
        case .newGoal:
            let goal = Goal(
                id: payload.id,
                name: payload.title,
                currencyCode: code,
                target: payload.amount,
                deadline: calendar.date(fromDay: payload.deadline),
                note: payload.note,
                createdAt: lists.today
            )
            return .goal(goal, saved: payload.saved)
        case .goalDeposit, .goalWithdrawal:
            guard let goal = lists.goals.first(where: { $0.id == payload.goalID }) else { return nil }
            return .goalMove(GoalMove(
                id: payload.id,
                goalID: goal.id,
                kind: payload.type == .goalWithdrawal ? .withdrawal : .deposit,
                amount: payload.amount ?? 0,
                currencyCode: payload.currency.nonEmpty ?? goal.currencyCode,
                day: day,
                note: payload.note,
                createdAt: lists.today
            ))
        case .debt:
            let kind = payload.direction?.debtKind ?? .borrowed
            let debt = Debt(
                id: payload.id,
                name: payload.title,
                kind: kind,
                category: .fitting(payload.code.flatMap { DebtCategory(rawValue: $0) } ?? .other, for: kind),
                amount: payload.amount ?? 0,
                currencyCode: code,
                dueDate: calendar.date(fromDay: payload.dueDay),
                note: payload.note,
                createdAt: lists.today
            )
            return .debt(debt, saved: payload.saved)
        case .repayment:
            guard let debt = lists.debts.first(where: { $0.id == payload.debtID }) else { return nil }
            
            let isInDebtCurrency = [nil, debt.currencyCode].contains(payload.currency.nonEmpty)
            return .repayment(DebtPayment(
                id: payload.id,
                debtID: debt.id,
                amount: isInDebtCurrency ? payload.amount ?? 0 : 0,
                currencyCode: debt.currencyCode,
                day: day,
                note: payload.note,
                createdAt: lists.today
            ))
        case .asset:
            return .asset(Asset(
                id: payload.id,
                name: payload.title,
                amount: payload.amount,
                currencyCode: code,
                category: payload.code.flatMap { AssetCategory(rawValue: $0) } ?? .other,
                note: payload.note,
                createdAt: lists.today
            ))
        case .ledgerEntry:
            guard let asset = lists.assets.first(where: { $0.id == payload.assetID }) else { return nil }
            return .ledgerEntry(AssetEntry(
                id: payload.id,
                assetID: asset.id,
                kind: payload.direction == .income ? .income : .expense,
                category: payload.code.flatMap { AssetEntryCategory(rawValue: $0) } ?? .other,
                amount: payload.amount ?? 0,
                currencyCode: payload.currency.nonEmpty ?? asset.currencyCode,
                day: day,
                note: payload.note,
                createdAt: lists.today
            ))
        case .category:
            guard !payload.title.isEmpty, let kind = payload.code.flatMap({ CategoryKind(rawValue: $0) }) else { return nil }
            return .category(name: payload.title, kind: kind)
        case .balance:
            return nil
        }
    }
    
    private static func categoryID(_ id: UUID?, kind: CategoryKind, lists: AssistantLists) -> UUID? {
        lists.categories.category(id: id, kind: kind)?.id
    }
}
