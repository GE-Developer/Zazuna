//
//  AssetItemFactory.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
struct AssetItemFactory {
    private var money: MoneyFormatter {
        Formatters.current.money
    }
    
    private let currency = CurrencyManager.shared
    private let entryStore = AssetEntryStore.shared
    private let ledger = LedgerItemFactory()
    
    func item(for asset: Asset, today: Date = AppDependencies.now) -> AssetItem {
        AssetItem(
            asset: asset,
            amount: asset.amount.map { money.trimmedStrings($0, code: asset.currencyCode) } ?? .noValue,
            convertedText: convertedText(for: asset),
            ledger: ledger.line(for: asset, entries: entryStore.entries(of: asset.id), today: today)
        )
    }
    
    private func convertedText(for asset: Asset) -> String? {
        guard let value = asset.amount, asset.currencyCode != currency.baseCode else { return nil }
        
        let amount = currency.convertToBase(value, from: asset.currencyCode)
        return money.convertedText(amount, code: currency.baseCode)
    }
}
