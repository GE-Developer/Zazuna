//
//  WidgetUpdater.swift
//  Zazuna
//
//  Created by GE-Developer
//

import WidgetKit

@MainActor
final class WidgetUpdater {
    var source: WidgetSource? {
        let needsBalance = purchases.isPremium && balanceSettings.isOn
        let balance = balanceService.current
        guard !needsBalance || balance?.baseCode == currency.baseCode else { return nil }
        
        return WidgetSource(
            payments: payments.payments,
            isPremium: purchases.isPremium,
            premiumUntil: purchases.premiumUntil,
            languageID: language.currentLanguageID,
            accentColor: accent.currentColor,
            baseCode: currency.baseCode,
            rates: currency.rates,
            spends: spendMonth,
            balance: needsBalance ? balance?.widget : nil
        )
    }
    
    private var spendMonth: SpendMonth {
        let now = AppDependencies.now
        let spends = spendStore.spends(inMonthOf: now)
        return SpendMonth(
            month: Calendar.zazuna.monthString(from: now),
            amount: totals.summary(of: spends).amount,
            categories: Array(slices.categories(of: spends).prefix(categoryLimit))
        )
    }
    
    private var generation = 0
    
    static let shared = WidgetUpdater()
    
    private let payments = PaymentStore.shared
    private let purchases = PurchaseManager.shared
    private let language = LanguageManager.shared
    private let accent = AccentColorManager.shared
    private let currency = CurrencyManager.shared
    private let spendStore = SpendStore.shared
    private let balanceSettings = BalanceSettings.shared
    private let balanceService = BalanceService.shared
    private let totals = MonthTotals()
    private let slices = MonthSlices()
    private let categoryLimit = 3
    private let pictures = RemoteImageStore.shared
    private let builder = WidgetSnapshotBuilder()
    private let store = WidgetStore()
    
    private init() {}
    
    func update(_ source: WidgetSource) {
        let now = AppDependencies.now
        let generation = self.generation
        
        StorageQueue.run { [builder, store] in
            let snapshot = builder.snapshot(of: source, now: now)
            guard store.save(snapshot) else { return }
            
            Task { @MainActor in
                guard generation == self.generation else { return }
                WidgetCenter.shared.reloadAllTimelines()
                await self.savePictures(for: snapshot)
            }
        }
    }
    
    func clear() {
        generation += 1
        
        StorageQueue.run { [store] in
            guard store.remove() else { return }
            Task { @MainActor in WidgetCenter.shared.reloadAllTimelines() }
        }
    }
    
    private func savePictures(for snapshot: WidgetSnapshot) async {
        if await pictures.saveMissing(snapshot.pictureURLs) {
            WidgetCenter.shared.reloadAllTimelines()
        }
    }
}
