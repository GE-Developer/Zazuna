//
//  WidgetSource.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct WidgetSource: Equatable {
    var currency: CurrencySnapshot {
        CurrencySnapshot(baseCode: baseCode, rates: rates)
    }
    
    let payments: [Payment]
    let isPremium: Bool
    let premiumUntil: Date?
    let languageID: String
    let accentColor: AccentColor
    let baseCode: String
    let rates: ExchangeRates?
    let spends: SpendMonth?
    let balance: WidgetBalance?
}
