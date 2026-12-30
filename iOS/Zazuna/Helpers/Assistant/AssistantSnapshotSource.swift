//
//  AssistantSnapshotSource.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
struct AssistantSnapshotSource {
    let appIcon: @MainActor () -> AppIcon
    
    private let stack = CoreDataStack.shared
    private let ai = AIManager.shared
    private let profile = ProfileManager.shared
    private let languages = LanguageManager.shared
    private let currency = CurrencyManager.shared
    private let purchases = PurchaseManager.shared
    private let categoryStore = CategoryStore.shared
    private let paymentStore = PaymentStore.shared
    private let planStore = IncomePlanStore.shared
    private let goalStore = GoalStore.shared
    private let moveStore = GoalMoveStore.shared
    private let debtStore = DebtStore.shared
    private let assetStore = AssetStore.shared
    private let entryStore = AssetEntryStore.shared
    private let balanceStore = BalanceStore.shared
    private let balanceService = BalanceService.shared
    private let balanceSettings = BalanceSettings.shared
    private let importHistory = ImportHistoryStore.shared
    private let spendStore = SpendStore.shared
    private let incomeStore = SpendStore.incomes
    private let themes = ThemeManager.shared
    private let accents = AccentColorManager.shared
    private let motion = MotionManager.shared
    private let haptics = HapticsManager.shared
    
    func make(journals: JournalNeed, chatDrafts: [DraftPayload], now: Date) async throws -> AssistantSnapshot {
        let generation = stack.storeGeneration
        let loaded = try await load(journals)
        guard stack.storeGeneration == generation else { throw CancellationError() }
        
        let categories = categoryStore.categories
        let debts = debtStore.debts
        let assets = assetStore.assets
        return AssistantSnapshot(
            today: now,
            calendar: .zazuna,
            locale: languages.locale,
            language: ai.language,
            name: profile.name,
            currency: currency.snapshot,
            entryCode: currency.entryCode,
            knownCodes: Set(currency.codes),
            categories: categories,
            categoryNames: Dictionary(uniqueKeysWithValues: categories.map { ($0.id, $0.title) }),
            payments: paymentStore.payments,
            plans: planStore.plans,
            goals: goalStore.goals,
            moves: moveStore.allMoves,
            debts: debts,
            debtPayments: Dictionary(uniqueKeysWithValues: debts.map { ($0.id, debtStore.payments(of: $0.id)) }),
            assets: assets,
            entries: Dictionary(uniqueKeysWithValues: assets.map { ($0.id, entryStore.entries(of: $0.id)) }),
            balanceRecords: balanceStore.records,
            balance: balanceService.current,
            isBalanceOn: balanceSettings.isOn,
            settings: AssistantSettings(
                entryChoice: currency.entryChoice,
                theme: themes.theme,
                accent: accents.currentColor,
                appIcon: appIcon(),
                isBackgroundAnimated: motion.isBackgroundAnimated,
                backgroundIntensity: motion.backgroundIntensity,
                isHapticsOn: haptics.isHapticsOn,
                languageID: languages.currentLanguageID
            ),
            imports: importHistory.records,
            spends: loaded.spends,
            incomes: loaded.incomes,
            chatDrafts: chatDrafts,
            isPremium: purchases.isPremium
        )
    }
    
    private func load(_ journals: JournalNeed) async throws -> (spends: [Spend], incomes: [Spend]) {
        let day: String?
        switch journals {
        case .none: return ([], [])
        case .since(let since): day = since
        case .all: day = nil
        }
        
        async let spends = spendStore.load(since: day)
        async let incomes = incomeStore.load(since: day)
        return try await (spends, incomes)
    }
}
