//
//  AmountConversionTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
struct AmountConversionTests {
    private let money = MoneyFormatter(locale: Locale(identifier: "en_US"))
    
    private func conversion(rate: Decimal? = 2) -> AmountConversion {
        AmountConversion(baseCode: "USD", money: money) { amount, _ in rate.map { amount / $0 } }
    }
    
    @Test func showsOnlyForAnotherCurrency() {
        #expect(conversion().isShown(for: "GEL"))
        #expect(!conversion().isShown(for: "USD"))
        #expect(conversion().text(for: 100, code: "USD") == nil)
    }
    
    @Test func needsAnAmountAboveZeroAndARate() {
        #expect(conversion().text(for: nil, code: "GEL") == nil)
        #expect(conversion().text(for: 0, code: "GEL") == nil)
        #expect(conversion(rate: nil).text(for: 100, code: "GEL") == nil)
    }
    
    @Test func zeroMirrorsThePlaceholder() {
        #expect(conversion().zeroText(for: "GEL") == String(format: L10n("Assets.converted"), "$0"))
        #expect(conversion().zeroText(for: "USD") == nil)
        #expect(conversion(rate: nil).zeroText(for: "GEL") == nil)
    }
    
    @Test func roundsToWholeUnits() {
        #expect(conversion().text(for: 1_250, code: "GEL") == String(format: L10n("Assets.converted"), "$625"))
        #expect(conversion().spokenText(for: 1_250, code: "GEL") != nil)
    }
    
    @Test func smallAmountsKeepTheirCents() {
        #expect(conversion().text(for: Decimal(string: "0.9")!, code: "GEL") == String(format: L10n("Assets.converted"), "$0.45"))
    }
    
    @Test func negativeAmountKeepsItsMinus() throws {
        let cents = try #require(Decimal(string: "-0.9"))
        let texts = [conversion().text(for: -1_250, code: "GEL"), conversion().text(for: cents, code: "GEL"), conversion().spokenText(for: -1_250, code: "GEL")]
        
        #expect(texts[0] == String(format: L10n("Assets.converted"), "\u{2212}$625"))
        #expect(texts[1] == String(format: L10n("Assets.converted"), "\u{2212}$0.45"))
        #expect(texts[2] == String(format: L10n("Amount.converted.spoken"), "\u{2212}$625.00"))
        #expect(texts.allSatisfy { $0?.contains("-") == false })
        #expect(conversion(rate: nil).text(for: -1_250, code: "GEL") == nil)
    }
}
