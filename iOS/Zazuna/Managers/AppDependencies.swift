//
//  AppDependencies.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct AppDependencies: Sendable {
    @TaskLocal static var scoped: AppDependencies?
    
    static var now: Date {
        scoped?.clock() ?? .now
    }
    
    static var defaults: UserDefaults {
        scoped?.defaults ?? .standard
    }
    
    let stack: CoreDataStack
    let payments: PaymentStore
    let spends: SpendStore
    let incomes: SpendStore
    let categories: CategoryStore
    let plans: IncomePlanStore
    let assets: AssetStore
    let entries: AssetEntryStore
    let goals: GoalStore
    let moves: GoalMoveStore
    let debts: DebtStore
    let balance: BalanceStore
    let balanceService: BalanceService
    let balanceSettings: BalanceSettings
    let chats: AssistantStore
    let currency: CurrencyManager
    let purchases: PurchaseManager
    let router: AppRouter
    let network: NetworkMonitor
    let profile: ProfileManager
    let importHistory: ImportHistoryStore
    let ai: AIManager
    let costs: CostSettings
    let sorting: SortSettings
    nonisolated(unsafe) let defaults: UserDefaults
    let clock: @Sendable () -> Date
}
