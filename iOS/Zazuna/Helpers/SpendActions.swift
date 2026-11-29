//
//  SpendActions.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class SpendActions {
    var spendToShow: Spend?
    
    let changes = ChangeRunner()
    let deletion = DeleteRequest<SpendItem>()
    
    private let totals = MonthTotals()
    private let planStore = IncomePlanStore.shared
    private let goalMoves = GoalMoveStore.shared
    private let goals = GoalService()
    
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
            try goals.save(income: income, shares: shares)
            
            if let rule, var plan = planStore.plan(id: income.planID) {
                plan.goalSplits = rule
                try planStore.save(plan)
            }
        }
    }
    
    func repeatToday(_ spend: Spend) {
        var copy = spend
        copy.id = UUID()
        copy.day = Calendar.zazuna.startOfDay(for: .now)
        copy.planID = nil
        copy.planDay = nil
        copy.createdAt = .now
        
        let snapshot = totals.snapshot(of: copy)
        changes.run(.success) { try store(for: snapshot).save(snapshot) }
    }
    
    func show(_ item: SpendItem) {
        spendToShow = item.spend
    }
    
    func requestDelete(_ item: SpendItem) {
        deletion.request(item)
    }
    
    func delete(_ item: SpendItem) {
        changes.run { try store(for: item.spend).delete(item.spend) }
    }
    
    private func store(for spend: Spend) -> SpendStore {
        .store(for: spend.kind)
    }
}
