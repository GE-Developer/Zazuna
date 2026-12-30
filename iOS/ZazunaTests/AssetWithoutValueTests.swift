//
//  AssetWithoutValueTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
struct AssetWithoutValueTests {
    @Test func assetWithoutValueIsKeptAndLeftOutOfTotals() throws {
        let stack = CoreDataStack(storeURL: URL(fileURLWithPath: "/dev/null"))
        let store = AssetStore(stack: stack, purchases: Fixture.purchases())
        let car = Asset(name: "Машина", amount: nil, currencyCode: "RUB", category: .vehicles)
        let flat = Asset(name: "Квартира", amount: 1_000_000, currencyCode: "RUB", category: .realEstate)
        try store.save(car)
        
        let loaded = try #require(AssetStore(stack: stack, purchases: Fixture.purchases()).asset(id: car.id))
        let summary = AssetCalculator().summary(of: [car, flat], convert: Fixture.sameCurrency)
        
        #expect(loaded.amount == nil)
        #expect(summary.amount == 1_000_000)
        #expect(summary.excludedCount == 0)
        #expect(AssetCalculator().sorted([car, flat], convert: Fixture.sameCurrency).map(\.name) == ["Квартира", "Машина"])
    }
    
    @Test func upkeepIsShownForAnAssetWithoutValue() {
        let calculator = AssetLedgerCalculator(calendar: Fixture.calendar)
        let today = Fixture.day("2026-11-27")
        let upkeep = calculator.trend(of: [Fixture.entry(.expense, 4_000, on: "2026-11-27")], value: nil, code: "RUB", today: today, exchange: Fixture.exchange)
        let income = calculator.trend(of: [Fixture.entry(.income, 100, on: "2026-11-01")], value: nil, code: "RUB", today: today, exchange: Fixture.exchange)
        
        #expect(upkeep == .ownership(monthly: 4_000, excludedCount: 0))
        #expect(income == nil)
    }
    
    @Test func assetWithoutRateIsStillCountedAsExcluded() {
        let flat = Asset(name: "Квартира", amount: 100_000, currencyCode: "EUR", category: .realEstate)
        let summary = AssetCalculator().summary(of: [flat], convert: { _, _ in nil })
        
        #expect(summary.excludedCount == 1)
    }
}
