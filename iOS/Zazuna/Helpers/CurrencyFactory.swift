//
//  CurrencyFactory.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct CurrencyFactory {
    let locale: Locale
    
    private let sharedRegions: Set<String> = ["EU"]
    
    func currency(for code: String) -> Currency {
        let region = region(for: code)
        let name = locale.localizedString(forCurrencyCode: code) ?? code
        
        return Currency(
            code: code,
            name: name.capitalizedFirst(with: locale),
            symbol: symbol(for: code),
            country: region.flatMap { locale.localizedString(forRegionCode: $0) },
            flag: region.map { flag(for: $0) }
        )
    }
    
    private func region(for code: String) -> String? {
        let region = String(code.prefix(2))
        let isKnown = Locale.Region.isoRegions.contains(Locale.Region(region))
        return isKnown || sharedRegions.contains(region) ? region : nil
    }
    
    private func symbol(for code: String) -> String {
        let style = Decimal.FormatStyle
            .Currency(code: code, locale: locale)
            .presentation(.narrow)
            .precision(.fractionLength(0))
        
        return Decimal(0)
            .formatted(style)
            .filter { !$0.isNumber && !$0.isWhitespace }
    }
    
    private func flag(for region: String) -> String {
        let base: UInt32 = 0x1F1E6 - 65
        let scalars = region.unicodeScalars.compactMap { Unicode.Scalar(base + $0.value) }
        return String(String.UnicodeScalarView(scalars))
    }
}
