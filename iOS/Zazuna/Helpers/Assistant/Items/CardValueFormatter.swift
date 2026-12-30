//
//  CardValueFormatter.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
struct CardValueFormatter {
    let locale: Locale
    let calendar: Calendar
    
    func strings(_ value: MoneyValue) -> MoneyStrings {
        let money = MoneyFormatter(locale: locale)
        let amount = value.amount.rounded(fractionDigits: CurrencyDigits.fractionDigits(of: value.code))
        return money.minusStrings(money.trimmedStrings(amount, code: value.code))
    }
    
    func text(_ value: FactValue) -> String {
        guard case .money(let money) = value else { return FactFormatter(locale: locale, calendar: calendar).string(value) }
        return strings(money).full
    }
}
