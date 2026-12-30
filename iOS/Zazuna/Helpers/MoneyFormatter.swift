//
//  MoneyFormatter.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct MoneyFormatter {
    let locale: Locale
    
    func string(_ amount: Decimal, code: String) -> String {
        amount.formatted(style(for: code))
    }
    
    func strings(_ amount: Decimal, code: String) -> MoneyStrings {
        MoneyStrings(
            full: string(amount, code: code),
            rounded: amount.formatted(style(for: code).precision(.fractionLength(0))),
            compact: compact(amount, code: code)
        )
    }
    
    func trimmedStrings(_ amount: Decimal, code: String) -> MoneyStrings {
        amount.isWhole ? roundedStrings(amount, code: code) : strings(amount, code: code)
    }
    
    func roundedStrings(_ amount: Decimal, code: String) -> MoneyStrings {
        let strings = strings(amount, code: code)
        return MoneyStrings(full: strings.rounded, rounded: strings.rounded, compact: strings.compact)
    }
    
    func signedString(_ amount: Decimal, code: String) -> String {
        amount.formatted(style(for: code).precision(.fractionLength(0)).sign(strategy: .always()))
    }
    
    func signedStrings(_ amount: Decimal, code: String) -> MoneyStrings {
        let style = style(for: code).sign(strategy: .always(showZero: false))
        let rounded = amount.formatted(style.precision(.fractionLength(0)))
        
        return MoneyStrings(
            full: minus(amount.isWhole ? rounded : amount.formatted(style)),
            rounded: minus(rounded),
            compact: minus(compact(amount, style: style))
        )
    }
    
    func minusStrings(_ strings: MoneyStrings) -> MoneyStrings {
        MoneyStrings(
            spoken: strings.spoken.map { minus($0) },
            full: minus(strings.full),
            rounded: minus(strings.rounded),
            compact: minus(strings.compact)
        )
    }
    
    @MainActor
    func strings(_ amount: Decimal?, code: String) -> MoneyStrings {
        amount.map { strings($0, code: code) } ?? .unpriced
    }
    
    @MainActor
    func approximateStrings(_ strings: MoneyStrings, if isApproximate: Bool = true) -> MoneyStrings {
        guard isApproximate else { return strings }
        
        return MoneyStrings(
            spoken: String(format: L10n("Amount.converted.spoken"), strings.spokenText),
            full: String(format: L10n("Assets.converted"), strings.full),
            rounded: String(format: L10n("Assets.converted"), strings.rounded),
            compact: String(format: L10n("Assets.converted"), strings.compact)
        )
    }
    
    @MainActor
    func convertedText(_ amount: Decimal?, code: String) -> String {
        guard let amount else { return L10n("Assets.noRate") }
        return String(format: L10n("Assets.converted"), strings(amount, code: code).rounded)
    }
    
    private func compact(_ amount: Decimal, code: String) -> String {
        compact(amount, style: style(for: code))
    }
    
    private func compact(_ amount: Decimal, style: Decimal.FormatStyle.Currency) -> String {
        if #available(macOS 15, *) {
            return amount.formatted(style.notation(.compactName).precision(.fractionLength(0...2)))
        }
        
        return amount.formatted(style.precision(.fractionLength(0...2)))
    }
    
    private func minus(_ text: String) -> String {
        text.replacingOccurrences(of: "-", with: "\u{2212}")
    }
    
    private func style(for code: String) -> Decimal.FormatStyle.Currency {
        Decimal.FormatStyle.Currency(code: code, locale: locale)
    }
}
