//
//  SpendSnapshotTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

struct SpendSnapshotTests {
    private let calculator = SpendCalculator()
    private let toRub: SpendCalculator.Conversion = { Fixture.exchange($0, $1, "RUB") }
    
    @Test func snapshotTakenOfflineIsFilledByTheLiveRateLater() {
        let offline = calculator.snapshot(of: Fixture.record(.spending, 10, code: "USD"), baseCode: "RUB") { _, _ in nil }
        
        #expect(offline.baseCode == "RUB")
        #expect(offline.baseAmount == nil)
        #expect(calculator.baseAmount(of: offline, baseCode: "RUB") { _, _ in nil } == nil)
        #expect(calculator.baseAmount(of: offline, baseCode: "RUB", convert: toRub) == 900)
    }
    
    @Test func switchingTheBaseCurrencyAndBackKeepsTheSavedSnapshot() {
        let saved = calculator.snapshot(of: Fixture.record(.spending, 10, code: "USD"), baseCode: "RUB", convert: toRub)
        let laterRate: SpendCalculator.Conversion = { amount, code in code == "USD" ? amount * 100 : nil }
        let euro = Decimal(9)
        
        #expect(saved.baseAmount == 900)
        #expect(calculator.baseAmount(of: saved, baseCode: "RUB", convert: laterRate) == 900)
        #expect(calculator.baseAmount(of: saved, baseCode: "EUR") { Fixture.exchange($0, $1, "EUR") } == euro)
        #expect(calculator.baseAmount(of: saved, baseCode: "USD") { _, _ in nil } == 10)
        #expect(calculator.baseAmount(of: saved, baseCode: "EUR") { _, _ in nil } == nil)
        #expect(calculator.summary(of: [saved, Fixture.record(.spending, 5, code: "EUR")], baseCode: "GBP") { _, _ in nil } == CostSummary(excludedCount: 2))
    }
}
