//
//  AssistantSnapshot + Reading.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation

extension AssistantSnapshot {
    static func reading(
        today: Date = Fixture.moment("2026-12-15", 15),
        name: String? = nil,
        categories: [PaymentCategory] = [],
        categoryNames: [UUID: String] = [:],
        payments: [Payment] = [],
        plans: [IncomePlan] = [],
        goals: [Goal] = [],
        moves: [GoalMove] = [],
        debts: [Debt] = [],
        debtPayments: [UUID: [DebtPayment]] = [:],
        assets: [Asset] = [],
        entries: [UUID: [AssetEntry]] = [:],
        balanceRecords: [BalanceRecord] = [],
        balance: BalanceState? = nil,
        isBalanceOn: Bool = false,
        imports: [ImportRecord] = [],
        spends: [Spend] = [],
        incomes: [Spend] = []
    ) -> AssistantSnapshot {
        AssistantSnapshot(
            today: today,
            calendar: Fixture.calendar,
            locale: Locale(identifier: "en_US"),
            language: "en",
            name: name,
            currency: CurrencySnapshot(baseCode: Usage.baseCode, rates: Fixture.rates),
            entryCode: Usage.baseCode,
            knownCodes: ["EUR", "RUB", "USD"],
            categories: categories,
            categoryNames: categoryNames,
            payments: payments,
            plans: plans,
            goals: goals,
            moves: moves,
            debts: debts,
            debtPayments: debtPayments,
            assets: assets,
            entries: entries,
            balanceRecords: balanceRecords,
            balance: balance,
            isBalanceOn: isBalanceOn,
            settings: AssistantSettings(
                entryChoice: nil,
                theme: .dark,
                accent: .hamster,
                appIcon: .light,
                isBackgroundAnimated: true,
                backgroundIntensity: 0.6,
                isHapticsOn: true,
                languageID: "ru"
            ),
            imports: imports,
            spends: spends.sorted { ($0.day, $0.createdAt) > ($1.day, $1.createdAt) },
            incomes: incomes.sorted { ($0.day, $0.createdAt) > ($1.day, $1.createdAt) },
            chatDrafts: [],
            isPremium: true
        )
    }
}
