//
//  AmountConversion.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
struct AmountConversion {
    let baseCode: String
    let convert: (Decimal, String) -> Decimal?
    
    private let money: MoneyFormatter
    
    init(
        baseCode: String = CurrencyManager.shared.baseCode,
        money: MoneyFormatter = Formatters.current.money,
        convert: @escaping (Decimal, String) -> Decimal? = { [currency = CurrencyManager.shared] in currency.convertToBase($0, from: $1) }
    ) {
        self.baseCode = baseCode
        self.money = money
        self.convert = convert
    }
    
    func isShown(for code: String) -> Bool {
        code != baseCode
    }
    
    func text(for amount: Decimal?, code: String) -> String? {
        strings(for: amount, code: code).map { String(format: L10n("Assets.converted"), $0) }
    }
    
    func zeroText(for code: String) -> String? {
        guard isShown(for: code), convert(1, code) != nil else { return nil }
        return String(format: L10n("Assets.converted"), money.strings(0, code: baseCode).rounded)
    }
    
    func spokenText(for amount: Decimal?, code: String) -> String? {
        strings(for: amount, code: code, isSpoken: true).map { String(format: L10n("Amount.converted.spoken"), $0) }
    }
    
    private func strings(for amount: Decimal?, code: String, isSpoken: Bool = false) -> String? {
        guard isShown(for: code), let amount, amount != 0, let converted = convert(amount, code) else { return nil }
        
        let strings = money.minusStrings(money.strings(converted, code: baseCode))
        guard !isSpoken else { return strings.spokenText }
        return converted.magnitude < 1 ? strings.full : strings.rounded
    }
}
