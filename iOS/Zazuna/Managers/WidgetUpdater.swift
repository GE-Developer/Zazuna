//
//  WidgetUpdater.swift
//  Zazuna
//
//  Created by GE-Developer
//

import WidgetKit

@MainActor
final class WidgetUpdater {
    var source: WidgetSource {
        WidgetSource(
            payments: payments.payments,
            isPremium: purchases.isPremium,
            premiumUntil: purchases.premiumUntil,
            languageID: language.currentLanguageID,
            accentColor: accent.currentColor,
            baseCode: currency.baseCode,
            rates: currency.rates,
            spends: spendMonth
        )
    }
    
    private var spendMonth: SpendMonth {
        let now = Date.now
        let spends = spendStore.spends(inMonthOf: now)
        return SpendMonth(
            month: String(Calendar.zazuna.dayString(from: now).prefix(7)),
            amount: totals.summary(of: spends).amount,
            categories: Array(slices.categories(of: spends).prefix(categoryLimit))
        )
    }
    
    static let shared = WidgetUpdater()
    
    private let payments = PaymentStore.shared
    private let purchases = PurchaseManager.shared
    private let language = LanguageManager.shared
    private let accent = AccentColorManager.shared
    private let currency = CurrencyManager.shared
    private let spendStore = SpendStore.shared
    private let totals = MonthTotals()
    private let slices = MonthSlices()
    private let categoryLimit = 3
    private let pictures = RemoteImageStore.shared
    private let builder = WidgetSnapshotBuilder()
    private let store = WidgetStore()
    
    private init() {}
    
    func update(now: Date = .now) {
        let snapshot = builder.snapshot(of: source, now: now)
        
        guard store.save(snapshot) else { return }
        
        WidgetCenter.shared.reloadAllTimelines()
        Task { await savePictures(for: snapshot) }
    }
    
    func clear() {
        guard store.remove() else { return }
        WidgetCenter.shared.reloadAllTimelines()
    }
    
    private func savePictures(for snapshot: WidgetSnapshot) async {
        if await pictures.saveMissing(snapshot.pictureURLs) {
            WidgetCenter.shared.reloadAllTimelines()
        }
    }
}
