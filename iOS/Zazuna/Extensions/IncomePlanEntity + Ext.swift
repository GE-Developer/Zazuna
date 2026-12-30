//
//  IncomePlanEntity + Ext.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

extension IncomePlanEntity {
    var plan: IncomePlan? {
        guard
            let id,
            let name,
            let currencyCode,
            let firstDate = Calendar.zazuna.date(fromDay: firstDay ?? "")
        else { return nil }
        
        return IncomePlan(
            id: id,
            name: name,
            amount: amount as Decimal?,
            currencyCode: currencyCode,
            cycle: BillingCycle(rawValue: cycle ?? "") ?? .monthly,
            firstDate: firstDate,
            categoryID: category?.id,
            note: note ?? "",
            isArchived: isArchived,
            pauses: PauseCoder().pauses(from: pauses ?? ""),
            skippedDays: Set((skippedDays ?? "").split(separator: separator).map { String($0) }),
            goalSplits: splits,
            sortOrder: Int(sortOrder),
            createdAt: createdAt ?? firstDate
        )
    }
    
    var incomeEntities: [SpendEntity] {
        (incomes as? Set<SpendEntity>).map { Array($0) } ?? []
    }
    
    private var separator: Character {
        ";"
    }
    
    private var splits: [UUID: Decimal] {
        let pairs = GoalSplitCoder().amounts(from: goalSplits ?? "").compactMap { key, amount in
            UUID(uuidString: key).map { ($0, amount) }
        }
        
        return Dictionary(pairs) { _, last in last }
    }
    
    func update(from plan: IncomePlan, category: CategoryEntity?) {
        id = plan.id
        name = plan.name
        amount = plan.amount.map { $0 as NSDecimalNumber }
        currencyCode = plan.currencyCode
        cycle = plan.cycle.rawValue
        firstDay = Calendar.zazuna.dayString(from: plan.firstDate)
        note = plan.note
        isArchived = plan.isArchived
        pauses = PauseCoder().text(from: plan.pauses)
        skippedDays = plan.skippedDays.sorted().joined(separator: String(separator))
        goalSplits = text(from: plan.goalSplits)
        sortOrder = Int32(plan.sortOrder)
        createdAt = plan.createdAt
        self.category = category
    }
    
    private func text(from splits: [UUID: Decimal]) -> String? {
        guard !splits.isEmpty else { return nil }
        return GoalSplitCoder().text(from: Dictionary(uniqueKeysWithValues: splits.map { ($0.key.uuidString, $0.value) }))
    }
}
