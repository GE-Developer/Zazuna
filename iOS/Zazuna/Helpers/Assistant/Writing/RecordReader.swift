//
//  RecordReader.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
struct RecordReader {
    private let spends = SpendStore.shared
    private let incomes = SpendStore.incomes
    private let payments = PaymentStore.shared
    private let plans = IncomePlanStore.shared
    private let goals = GoalStore.shared
    private let moves = GoalMoveStore.shared
    private let debts = DebtStore.shared
    private let assets = AssetStore.shared
    private let entries = AssetEntryStore.shared
    private let balance = BalanceStore.shared
    private let categories = CategoryStore.shared
    private let stack = CoreDataStack.shared
    
    func value(of ref: TargetRef) -> RecordValue? {
        switch ref {
        case .spend(let id): spends.spend(id: id).map { .spend($0) }
        case .income(let id): incomes.spend(id: id).map { .spend($0) }
        case .payment(let id): payments.payment(id: id).map { .payment($0) }
        case .charge(let id, let day): payments.payment(id: id).map { .paidMark($0.paidAmounts[day]) }
        case .plan(let id): plans.plan(id: id).map { .plan($0) }
        case .goal(let id): goals.goal(id: id).map { .goal($0) }
        case .goalMove(let id): moves.move(id: id).map { .goalMove($0) }
        case .debt(let id): debts.debt(id: id).map { .debt($0) }
        case .repayment(let id): debts.payment(id: id).map { .repayment($0) }
        case .asset(let id): assets.asset(id: id).map { .asset($0) }
        case .ledgerEntry(let id): entries.entry(id: id).map { .ledgerEntry($0) }
        case .balanceRecord(let id): balance.record(id: id).map { .balanceRecord($0) }
        case .category(let id): categories.category(id: id).map { .category($0) }
        case .expected: nil
        }
    }
    
    func isLocked(_ ref: TargetRef) -> Bool {
        lockedRecord(of: ref) != nil
    }
    
    func lockedRecord(of ref: TargetRef) -> RecordValue? {
        switch ref {
        case .payment(let id), .charge(let id, _): payments.lockedPayments.first { $0.id == id }.map { .payment($0) }
        case .goal(let id): lockedGoal(id)
        case .goalMove(let id): (try? stack.first(GoalMoveEntity.self, id: id))?.move.flatMap { lockedGoal($0.goalID) }
        case .debt(let id): lockedDebt(id)
        case .repayment(let id): (try? stack.first(DebtPaymentEntity.self, id: id))?.payment.flatMap { lockedDebt($0.debtID) }
        case .asset(let id): lockedAsset(id)
        case .ledgerEntry(let id): (try? stack.first(AssetEntryEntity.self, id: id))?.entry.flatMap { lockedAsset($0.assetID) }
        case .spend, .income, .plan, .balanceRecord, .category, .expected: nil
        }
    }
    
    private func lockedGoal(_ id: UUID) -> RecordValue? {
        goals.lockedGoals.first { $0.id == id }.map { .goal($0) }
    }
    
    private func lockedDebt(_ id: UUID) -> RecordValue? {
        debts.lockedDebts.first { $0.id == id }.map { .debt($0) }
    }
    
    private func lockedAsset(_ id: UUID) -> RecordValue? {
        assets.lockedAssets.first { $0.id == id }.map { .asset($0) }
    }
}
