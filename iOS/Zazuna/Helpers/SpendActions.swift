//
//  SpendActions.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class SpendActions: DeletionActions {
    @ObservationIgnored var onDeleted: ((Spend) -> Void)?
    
    var spendToShow: Spend?
    
    let changes: ChangeRunner
    let deletion = DeleteRequest<SpendItem>()
    
    private let totals = MonthTotals()
    private let editor = SpendEditor()
    private let planStore = IncomePlanStore.shared
    private let goalMoves = GoalMoveStore.shared
    private let goals = GoalService()
    private let keeper = BalanceKeeper()
    private let router = AppRouter.shared
    
    init(changes: ChangeRunner = ChangeRunner()) {
        self.changes = changes
    }
    
    func deleteMessage(for item: SpendItem) -> String {
        guard item.isIncome, !goalMoves.parts(ofIncome: item.spend.id).isEmpty else {
            return item.spend.kind.deleteMessage(title: item.title)
        }
        
        return String(format: L10n("Goals.Delete.income"), item.title)
    }
    
    func save(_ spend: Spend) -> Bool {
        changes.run(.success) { try store(for: spend).save(spend) }
    }
    
    func save(income: Spend, shares: [GoalShare], rule: [UUID: Decimal]?) -> Bool {
        changes.run(.success) {
            guard let rule, var plan = planStore.plan(id: income.planID) else {
                return try goals.save(income: income, shares: shares)
            }
            
            plan.goalSplits = rule
            try planStore.save(plan) { try goals.save(income: income, shares: shares) }
        }
    }
    
    func add(_ spends: [Spend]) -> Bool {
        let snapshots = spends.map { totals.snapshot(of: $0) }
        
        return changes.run(.success) {
            for snapshot in snapshots {
                try store(for: snapshot).save(snapshot)
            }
        }
    }
    
    @discardableResult
    func repeatToday(_ spend: Spend, id: UUID = UUID()) -> Bool {
        add([editor.repeated(spend, now: AppDependencies.now, id: id)])
    }
    
    func show(_ item: SpendItem) {
        spendToShow = item.spend
    }
    
    func edit(_ spend: Spend) {
        router.editSpend(spend)
    }
    
    @discardableResult
    func delete(_ item: SpendItem) -> Bool {
        guard changes.run(.light, { try keeper.delete(item.spend, now: AppDependencies.now) }) else { return false }
        
        onDeleted?(item.spend)
        return true
    }
    
    private func store(for spend: Spend) -> SpendStore {
        .store(for: spend.kind)
    }
}
