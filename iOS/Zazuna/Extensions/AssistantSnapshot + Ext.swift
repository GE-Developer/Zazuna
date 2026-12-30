//
//  AssistantSnapshot + Ext.swift
//  Zazuna
//
//  Created by GE-Developer
//

extension AssistantSnapshot {
    var lists: AssistantLists {
        AssistantLists(
            today: today,
            calendar: calendar,
            currency: currency,
            entryCode: entryCode,
            categories: categories,
            categoryNames: categoryNames,
            payments: payments,
            plans: plans,
            goals: goals,
            debts: debts,
            assets: assets
        )
    }
}
