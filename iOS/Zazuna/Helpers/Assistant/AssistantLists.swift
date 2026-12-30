//
//  AssistantLists.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct AssistantLists: Sendable {
    let today: Date
    let calendar: Calendar
    let currency: CurrencySnapshot
    let entryCode: String
    let categories: [PaymentCategory]
    let categoryNames: [UUID: String]
    let payments: [Payment]
    let plans: [IncomePlan]
    let goals: [Goal]
    let debts: [Debt]
    let assets: [Asset]
}

// MARK: - Stores
extension AssistantLists {
    @MainActor
    init(calendar: Calendar, now: Date) {
        let currency = CurrencyManager.shared
        let categories = CategoryStore.shared.categories
        
        self.init(
            today: now,
            calendar: calendar,
            currency: currency.snapshot,
            entryCode: currency.entryCode,
            categories: categories,
            categoryNames: Dictionary(uniqueKeysWithValues: categories.map { ($0.id, $0.title) }),
            payments: PaymentStore.shared.payments,
            plans: IncomePlanStore.shared.plans,
            goals: GoalStore.shared.goals,
            debts: DebtStore.shared.debts,
            assets: AssetStore.shared.assets
        )
    }
}
