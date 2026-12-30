//
//  UserAssetTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
struct UserAssetTests {
    private let ledger = AssetLedgerCalculator(calendar: Fixture.calendar)
    private let calculator = AssetCalculator()
    
    private func asset(_ name: String, _ amount: Decimal, code: String = "RUB", category: AssetCategory = .realEstate, minutesAgo: Double = 0, in usage: Usage) throws -> Asset {
        var asset = Asset(name: name, amount: amount, currencyCode: code, category: category)
        asset.createdAt = Fixture.day("2026-01-01").addingTimeInterval(12 * 3_600 - minutesAgo * 60)
        try usage.assets.save(asset)
        return asset
    }
    
    private func entry(_ kind: AssetEntryKind, _ amount: Decimal, code: String = "RUB", category: AssetEntryCategory = .other, on day: String, to asset: Asset, exchange: @escaping ConversionCalculator.Exchange = Fixture.exchange, in usage: Usage) throws -> AssetEntry {
        let draft = AssetEntry(assetID: asset.id, kind: kind, category: category, amount: 0, currencyCode: code, day: Fixture.day(day))
        let entry = ledger.edited(draft, amount: amount, from: draft, assetCode: asset.currencyCode, exchange: exchange)
        try usage.entries.save(entry)
        return entry
    }
    
    private func summary(of asset: Asset, in usage: Usage, exchange: @escaping ConversionCalculator.Exchange = Fixture.exchange) -> LedgerSummary {
        ledger.summary(of: usage.entries.entries(of: asset.id), code: asset.currencyCode, exchange: exchange)
    }
    
    @Test func assetKeepsEveryFieldAfterRelaunch() throws {
        let usage = try Usage()
        var flat = Asset(name: "  Квартира  ", amount: 0, currencyCode: "RUB", category: .realEstate, note: "  Сдаётся  ")
        flat.icon = .apartment
        flat.name = flat.name.trimmingCharacters(in: .whitespacesAndNewlines)
        flat.note = flat.note.trimmingCharacters(in: .whitespacesAndNewlines)
        flat.amount = 12_500_000
        try usage.assets.save(flat)
        
        let stored = try #require(try usage.reopened().assets.asset(id: flat.id))
        
        #expect(stored.name == "Квартира")
        #expect(stored.note == "Сдаётся")
        #expect(stored.amount == 12_500_000)
        #expect(stored.currencyCode == "RUB")
        #expect(stored.category == .realEstate)
        #expect(stored.icon == .apartment)
    }
    
    @Test func assetsHeaderAddsUpInBaseCurrencyAndCountsUnknownOnes() throws {
        let usage = try Usage()
        usage.purchases.testTier = .premium
        _ = try asset("Квартира", 5_000_000, minutesAgo: 3, in: usage)
        _ = try asset("Вклад", 10_000, code: "USD", category: .deposits, minutesAgo: 2, in: usage)
        _ = try asset("Монеты", 7, code: "XYZ", category: .valuables, minutesAgo: 1, in: usage)
        
        let total = calculator.summary(of: try usage.reopened().assets.assets, convert: Usage.toBase)
        
        #expect(total.amount == 5_900_000)
        #expect(total.excludedCount == 1)
    }
    
    @Test func ledgerNeverChangesTheAssetValueOrTheRestOfTheApp() throws {
        let usage = try Usage()
        let flat = try asset("Квартира", 5_000_000, in: usage)
        _ = try entry(.income, 50_000, category: .rent, on: "2026-10-05", to: flat, in: usage)
        _ = try entry(.income, 50_000, category: .rent, on: "2026-11-05", to: flat, in: usage)
        _ = try entry(.expense, 5_000, on: "2026-11-10", to: flat, in: usage)
        
        let reopened = try usage.reopened()
        let ledgerTotal = summary(of: flat, in: reopened)
        
        #expect(try #require(reopened.assets.asset(id: flat.id)).amount == 5_000_000)
        #expect(calculator.summary(of: reopened.assets.assets, convert: Usage.toBase).amount == 5_000_000)
        #expect(ledgerTotal.income == 100_000)
        #expect(ledgerTotal.expense == 5_000)
        #expect(ledgerTotal.net == 95_000)
        #expect(reopened.history().isEmpty)
        #expect(!reopened.incomes.hasSpends)
        #expect(!reopened.spends.hasSpends)
    }
    
    @Test func entryInAnotherCurrencyKeepsTheRateOfItsDay() throws {
        let usage = try Usage()
        let deposit = try asset("Вклад", 1_000, code: "USD", category: .deposits, in: usage)
        let interest = try entry(.income, 9_000, category: .interest, on: "2026-11-05", to: deposit, in: usage)
        let laterRates: ConversionCalculator.Exchange = { amount, source, target in
            source == target ? amount : (source == "RUB" ? amount / 100 : amount * 100)
        }
        
        #expect(summary(of: deposit, in: try usage.reopened(), exchange: laterRates).income == 100)
        
        var draft = try #require(usage.entries.entry(id: interest.id))
        let initial = draft
        draft.note = "Проценты за октябрь"
        try usage.entries.save(ledger.edited(draft, amount: draft.amount, from: initial, assetCode: deposit.currencyCode, exchange: laterRates))
        
        #expect(try #require(try usage.reopened().entries.entry(id: interest.id)).assetAmount == 100)
        
        let renamed = try #require(usage.entries.entry(id: interest.id))
        try usage.entries.save(ledger.edited(renamed, amount: 10_000, from: renamed, assetCode: deposit.currencyCode, exchange: laterRates))
        
        #expect(try #require(try usage.reopened().entries.entry(id: interest.id)).assetAmount == 100)
        #expect(try #require(try usage.reopened().entries.entry(id: interest.id)).amount == 10_000)
    }
    
    @Test func changingTheAssetCurrencyRecountsEntriesWithoutLosingThem() throws {
        let usage = try Usage()
        var car = try asset("Машина", 2_700_000, category: .vehicles, in: usage)
        _ = try entry(.expense, 9_000, on: "2026-10-01", to: car, in: usage)
        _ = try entry(.expense, 18_000, on: "2026-11-01", to: car, in: usage)
        
        car.currencyCode = "USD"
        car.amount = 30_000
        try usage.assets.save(car)
        
        let reopened = try usage.reopened()
        let stored = reopened.entries.entries(of: car.id)
        
        #expect(stored.count == 2)
        #expect(Set(stored.map(\.amount)) == [9_000, 18_000])
        #expect(summary(of: car, in: reopened).expense == 300)
    }
    
    @Test func deletingAnEntryKeepsTheOthers() throws {
        let usage = try Usage()
        let flat = try asset("Квартира", 5_000_000, in: usage)
        _ = try entry(.income, 50_000, category: .rent, on: "2026-10-05", to: flat, in: usage)
        let repair = try entry(.expense, 20_000, on: "2026-11-10", to: flat, in: usage)
        try usage.entries.delete(repair)
        
        let reopened = try usage.reopened()
        
        #expect(reopened.entries.entries(of: flat.id).map(\.amount) == [50_000])
        #expect(summary(of: flat, in: reopened).net == 50_000)
    }
    
    @Test func deletingAnAssetRemovesItsEntriesAsTheDialogWarns() throws {
        let usage = try Usage()
        usage.purchases.testTier = .premium
        let flat = try asset("Квартира", 5_000_000, minutesAgo: 2, in: usage)
        let car = try asset("Машина", 2_000_000, category: .vehicles, minutesAgo: 1, in: usage)
        _ = try entry(.income, 50_000, category: .rent, on: "2026-10-05", to: flat, in: usage)
        _ = try entry(.expense, 9_000, on: "2026-10-01", to: car, in: usage)
        
        #expect(usage.entries.storedCount(of: flat.id) == 1)
        
        try usage.assets.delete(flat)
        usage.entries.refresh()
        
        let reopened = try usage.reopened()
        
        #expect(reopened.assets.assets.map(\.name) == ["Машина"])
        #expect(try reopened.stack.count(of: AssetEntryEntity.self) == 1)
        #expect(reopened.entries.entries(of: car.id).map(\.amount) == [9_000])
        #expect(usage.entries.entries(of: flat.id).isEmpty)
    }
    
    @Test func repeatingAnEntryTodayMakesAFreshCopy() throws {
        let usage = try Usage()
        let flat = try asset("Квартира", 5_000_000, in: usage)
        let rent = try entry(.income, 50_000, category: .rent, on: "2026-10-05", to: flat, in: usage)
        let now = Fixture.day("2026-11-28").addingTimeInterval(9 * 3_600)
        let copy = ledger.snapshot(of: ledger.repeated(rent, now: now), assetCode: flat.currencyCode, exchange: Fixture.exchange)
        try usage.entries.save(copy)
        
        let reopened = try usage.reopened()
        let stored = try #require(reopened.entries.entry(id: copy.id))
        
        #expect(copy.id != rent.id)
        #expect(stored.day == Fixture.day("2026-11-28"))
        #expect(stored.amount == 50_000)
        #expect(stored.category == .rent)
        #expect(reopened.entries.entries(of: flat.id).count == 2)
    }
    
    @Test func freeVersionKeepsExtraAssetsLockedButStored() throws {
        let usage = try Usage()
        _ = try asset("Квартира", 5_000_000, minutesAgo: 2, in: usage)
        let car = try asset("Машина", 2_000_000, category: .vehicles, minutesAgo: 1, in: usage)
        _ = try entry(.expense, 9_000, on: "2026-10-01", to: car, in: usage)
        
        let reopened = try usage.reopened()
        
        #expect(reopened.assets.assets.map(\.name) == ["Квартира"])
        #expect(reopened.assets.lockedAssets.map(\.name) == ["Машина"])
        #expect(calculator.summary(of: reopened.assets.assets, convert: Usage.toBase).amount == 5_000_000)
        
        usage.purchases.testTier = .premium
        #expect(reopened.assets.assets.map(\.name).sorted() == ["Квартира", "Машина"])
        #expect(reopened.entries.entries(of: car.id).map(\.amount) == [9_000])
    }
}
