//
//  AmountInput.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
struct AmountInput {
    var text: String
    
    var value: Decimal? {
        parser.amount(from: text)
    }
    
    var hasChanges: Bool {
        text != initialText
    }
    
    var zero: String {
        parser.digits.first ?? "0"
    }
    
    let placeholder: String
    
    private let initialText: String
    private let locale: Locale
    private let parser: AmountParser
    
    init(_ amount: Decimal?) {
        locale = LanguageManager.shared.locale
        parser = AmountParser(locale: locale)
        initialText = parser.text(from: amount)
        text = initialText
        placeholder = Decimal(0).formatted(.number.precision(.fractionLength(2)).locale(locale))
    }
    
    func separator(for code: String) -> String? {
        let digits = CurrencyDigits.fractionDigits(of: code)
        return digits > 0 ? locale.decimalSeparator ?? "." : nil
    }
    
    func unit(for code: String) -> String {
        CurrencyFactory(locale: locale).currency(for: code).symbol
    }
    
    mutating func fill(_ amount: Decimal) {
        text = parser.text(from: amount)
    }
    
    mutating func sanitize(for code: String) {
        let clean = parser.sanitized(text, fractionDigits: CurrencyDigits.fractionDigits(of: code))
        
        if clean != text {
            text = clean
        }
    }
}
