//
//  CardDeleter.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
struct CardDeleter {
    let changes: ChangeRunner
    let spends: SpendActions
    let payments: PaymentActions
    let plans: IncomePlanActions
    let goals: GoalActions
    let moves: GoalMoveActions
    let debts: DebtActions
    let repayments: DebtPaymentActions
    let assets: AssetActions
    let entries: AssetEntryActions
    let balance: BalanceActions
    
    private let moveStore = GoalMoveStore.shared
    private let assetStore = AssetStore.shared
    private let keeper = BalanceKeeper()
    private let spendItems = SpendItemFactory()
    private let ledgerItems = LedgerItemFactory()
    
    func question(for type: TargetType, count: Int) -> String {
        switch type {
        case .income: L10n("\(count) Assistant.deleteIncomes.question")
        case .subscription: L10n("\(count) Assistant.deleteSubscriptions.question")
        case .bill: L10n("\(count) Assistant.deleteBills.question")
        default: L10n("\(count) Assistant.deleteExpenses.question")
        }
    }
    
    func message(for type: TargetType, refs: [TargetRef]) -> String {
        let count = refs.count
        
        switch type {
        case .income:
            let hasParts = refs.contains { ref in AssistantSelector.itemID(of: ref).map { !moveStore.parts(ofIncome: $0).isEmpty } ?? false }
            return hasParts ? L10n("\(count) Assistant.deleteIncomes.goals") : L10n("\(count) Assistant.deleteIncomes.message")
        case .subscription:
            return L10n("\(count) Assistant.deleteSubscriptions.message")
        case .bill:
            return L10n("\(count) Assistant.deleteBills.message")
        default:
            return L10n("\(count) Assistant.deleteExpenses.message")
        }
    }
    
    func message(for value: RecordValue) -> String? {
        switch value {
        case .spend(let spend): spends.deleteMessage(for: spendItems.item(for: spend))
        case .payment(let payment): payments.deleteMessage(for: payment)
        case .plan(let plan): plans.deleteMessage(for: plan)
        case .goal(let goal): goals.deleteMessage(for: goal)
        case .goalMove(let move): moves.deleteMessage(for: move)
        case .debt(let debt): debts.deleteMessage(for: debt)
        case .repayment(let payment): repayments.deleteMessage(for: payment)
        case .asset(let asset): assets.deleteMessage(for: asset)
        case .ledgerEntry(let entry): ledgerItem(for: entry).map { entries.deleteMessage(for: $0) }
        case .balanceRecord(let record): balance.deleteMessage(for: record)
        case .category, .paidMark: nil
        }
    }
    
    func delete(_ value: RecordValue) -> Bool {
        switch value {
        case .spend(let spend): spends.delete(spendItems.item(for: spend))
        case .payment(let payment): payments.delete(payment)
        case .plan(let plan): plans.delete(plan)
        case .goal(let goal): goals.delete(goal)
        case .goalMove(let move): moves.delete(move)
        case .debt(let debt): debts.delete(debt)
        case .repayment(let payment): repayments.delete(payment)
        case .asset(let asset): assets.delete(asset)
        case .ledgerEntry(let entry): ledgerItem(for: entry).map { entries.delete($0) } ?? false
        case .balanceRecord(let record): balance.delete(record)
        case .category, .paidMark: false
        }
    }
    
    func delete(_ refs: [TargetRef]) async -> Bool {
        let ids = journalIDs(of: refs)
        let now = AppDependencies.now
        return await changes.run(.light) {
            try await keeper.delete(spendIDs: ids.spends, incomeIDs: ids.incomes, paymentIDs: ids.payments, now: now) { _ in }
        }
    }
    
    private func journalIDs(of refs: [TargetRef]) -> (spends: [UUID], incomes: [UUID], payments: [UUID]) {
        var ids: (spends: [UUID], incomes: [UUID], payments: [UUID]) = ([], [], [])
        for ref in refs {
            switch ref {
            case .spend(let id): ids.spends.append(id)
            case .income(let id): ids.incomes.append(id)
            case .payment(let id): ids.payments.append(id)
            default: break
            }
        }
        return ids
    }
    
    private func ledgerItem(for entry: AssetEntry) -> LedgerItem? {
        assetStore.asset(id: entry.assetID).map { ledgerItems.item(for: entry, asset: $0) }
    }
}
