//
//  AssetDetailScreenTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
struct AssetDetailScreenTests {
    private let october = Fixture.day("2026-10-01")
    private let november = Fixture.day("2026-11-01")
    
    private var money: MoneyFormatter {
        Formatters.current.money
    }
    
    @Test func theCurrentMonthOpensFirstAndPeriodsWiden() throws {
        let (usage, flat) = try flatWithEntries()
        let screen = usage.run { AssetDetailViewModel(asset: flat) }
        
        #expect(screen.period == .month(november))
        #expect(screen.headerAmount == signed(40_000))
        #expect(screen.isHeaderIncome)
        #expect(screen.groups.map(\.id) == ["day-2026-11-10", "day-2026-11-05"])
        #expect(screen.groups.map(\.total) == [signed(-10_000), signed(50_000)])
        
        screen.period = .all
        
        #expect(screen.headerAmount == signed(10_000))
        #expect(screen.groups.map(\.id) == ["month-2026-11-01", "month-2026-10-01"])
        
        screen.period = .month(october)
        
        #expect(screen.headerAmount == signed(-30_000))
        #expect(!screen.isHeaderIncome)
    }
    
    @Test func aTileShowsOneSideAndASecondTapShowsBoth() throws {
        let (usage, flat) = try flatWithEntries()
        let screen = usage.run { AssetDetailViewModel(asset: flat) }
        
        #expect(screen.showsTiles)
        #expect(screen.tileAmount(.income) == signed(50_000))
        #expect(screen.tileAmount(.expense) == signed(-10_000))
        #expect(screen.headerValue == spoken("Ledger.a11y.profit", 40_000))
        
        screen.select(.expense)
        
        #expect(screen.headerAmount == signed(-10_000))
        #expect(screen.headerValue == spoken("Ledger.a11y.expense", 10_000))
        #expect(screen.groups.map(\.id) == ["day-2026-11-10"])
        #expect(screen.isSelected(.expense))
        #expect(screen.isDimmed(.income))
        #expect(!screen.isDimmed(.expense))
        
        screen.select(.expense)
        
        #expect(screen.headerAmount == signed(40_000))
        #expect(!screen.isSelected(.expense))
        #expect(!screen.isDimmed(.income))
    }
    
    @Test func aChosenCategoryAndATileReplaceEachOther() throws {
        let (usage, flat) = try flatWithEntries()
        let screen = usage.run { AssetDetailViewModel(asset: flat) }
        screen.select(.income)
        screen.focus.id = AssetEntryCategory.cleaning.shareID
        screen.focusChanged()
        
        #expect(screen.kindFilter == nil)
        #expect(screen.shares.map(\.amount) == [6_000, 4_000])
        #expect(screen.headerAmount == signed(-4_000))
        #expect(screen.groups.flatMap(\.items).map(\.entry.category) == [.cleaning])
        
        screen.select(.income)
        
        #expect(screen.focus.id == nil)
        #expect(screen.headerAmount == signed(50_000))
        
        screen.focusChanged()
        
        #expect(screen.kindFilter == .income)
    }
    
    @Test func theTileFilterGoesAwayWithTheLastEntryOfOneSide() throws {
        let (usage, flat) = try flatWithEntries()
        let screen = usage.run { AssetDetailViewModel(asset: flat) }
        let rent = try #require(usage.entries.entries(of: flat.id).first { $0.kind == .income })
        screen.select(.income)
        screen.keepKindFilter()
        
        #expect(screen.kindFilter == .income)
        
        try usage.entries.delete(rent)
        screen.keepKindFilter()
        
        #expect(!screen.showsTiles)
        #expect(screen.kindFilter == nil)
        #expect(screen.headerAmount == signed(-10_000))
    }
    
    @Test func aSavedEntryIsNeverHiddenByThePeriodOrAFilter() throws {
        let (usage, flat) = try flatWithEntries()
        let screen = usage.run { AssetDetailViewModel(asset: flat) }
        screen.select(.income)
        
        try save(.expense, 7_000, on: "2026-10-20", .repairs, of: flat, in: usage)
        screen.revealLastSaved()
        
        #expect(screen.period == .month(october))
        #expect(screen.kindFilter == nil)
        #expect(screen.groups.map(\.id) == ["day-2026-10-20", "day-2026-10-15"])
        
        screen.focus.id = AssetEntryCategory.repairs.shareID
        screen.revealLastSaved()
        
        #expect(screen.focus.id == AssetEntryCategory.repairs.shareID)
        
        try save(.expense, 1_000, on: "2026-10-21", .mortgage, of: flat, in: usage)
        screen.revealLastSaved()
        
        #expect(screen.focus.id == nil)
        
        screen.focus.id = AssetEntryCategory.repairs.shareID
        try save(.income, 2_000, on: "2026-10-22", .rent, of: flat, in: usage)
        screen.revealLastSaved()
        
        #expect(screen.focus.id == nil)
        #expect(screen.period == .month(october))
    }
    
    @Test func anEntryOfAnotherAssetChangesNothing() throws {
        let (usage, flat) = try flatWithEntries()
        usage.purchases.testTier = .premium
        let car = try usage.asset("Машина", category: .vehicles)
        let screen = usage.run { AssetDetailViewModel(asset: flat) }
        screen.select(.income)
        
        try save(.expense, 7_000, on: "2026-09-20", .fuel, of: car, in: usage)
        screen.revealLastSaved()
        
        #expect(screen.period == .month(november))
        #expect(screen.kindFilter == .income)
    }
    
    @Test func anAssetWithIncomeShowsItsYieldAndWithoutIncomeItsUpkeep() throws {
        let (usage, flat) = try flatWithEntries()
        let screen = usage.run { AssetDetailViewModel(asset: flat) }
        let earning = try #require(screen.trend)
        
        #expect(earning.money == signed(10_000).rounded)
        #expect(earning.detail == String(format: L10n("Ledger.trend.yield"), Formatters.current.percent.ratioString(0.01)))
        #expect(earning.isIncome)
        
        let rent = try #require(usage.entries.entries(of: flat.id).first { $0.kind == .income })
        try usage.entries.delete(rent)
        let upkeep = try #require(screen.trend)
        
        #expect(upkeep.money == money.roundedStrings(Decimal(20_000), code: "RUB").full)
        #expect(upkeep.tail == L10n("Ledger.trend.monthly"))
        #expect(!upkeep.isIncome)
        #expect(upkeep.note == nil)
    }
    
    @Test func anEntryWithoutARateIsLeftOutAndCounted() throws {
        let (usage, flat) = try flatWithEntries()
        let screen = usage.run { AssetDetailViewModel(asset: flat) }
        
        #expect(screen.excludedText == nil)
        
        try save(.expense, 5, on: "2026-11-12", .repairs, of: flat, code: "GEL", in: usage)
        
        #expect(screen.headerAmount == signed(40_000))
        #expect(screen.excludedText == CostSummary.excludedText(count: 1))
        #expect(screen.trend?.note == CostSummary.excludedText(count: 1))
    }
    
    @Test func aNewMonthMovesTheCurrentPeriodButNotAChosenOne() throws {
        let (usage, flat) = try flatWithEntries()
        let evening = Fixture.moment("2026-11-30", 23)
        let current = usage.run(at: evening) { AssetDetailViewModel(asset: flat) }
        let chosen = usage.run(at: evening) { AssetDetailViewModel(asset: flat) }
        chosen.period = .month(october)
        
        usage.run(at: Fixture.moment("2026-12-01", 9)) {
            current.refreshToday()
            chosen.refreshToday()
        }
        
        #expect(current.period == .month(Fixture.day("2026-12-01")))
        #expect(chosen.period == .month(october))
    }
    
    @Test func theOpenJournalOwnsTheAddButtonUntilItCloses() throws {
        let (usage, flat) = try flatWithEntries()
        let screen = usage.run { AssetDetailViewModel(asset: flat) }
        usage.router.selectedTab = .assets
        screen.appeared()
        
        #expect(usage.router.ledgerAsset?.id == flat.id)
        
        usage.run { screen.add(.income) }
        
        #expect(usage.router.entryForm?.kind == .income)
        #expect(usage.router.entryForm?.assetID == flat.id)
        #expect(usage.router.entryForm?.day == Usage.today)
        
        screen.disappeared()
        
        #expect(usage.router.ledgerAsset == nil)
        #expect(!screen.isDeleted)
        
        try usage.assets.delete(flat)
        
        #expect(screen.isDeleted)
        #expect(!screen.hasEntries)
    }
    
    private func signed(_ amount: Decimal) -> MoneyStrings {
        money.signedStrings(amount, code: "RUB")
    }
    
    private func spoken(_ key: String.LocalizationValue, _ amount: Decimal) -> String {
        String(format: L10n(key), money.trimmedStrings(amount, code: "RUB").full)
    }
    
    private func flatWithEntries() throws -> (usage: Usage, flat: Asset) {
        let usage = try Usage()
        let flat = try usage.asset("Квартира", 1_000_000, minutesAgo: 1)
        try save(.expense, 30_000, on: "2026-10-15", .mortgage, of: flat, in: usage)
        try save(.income, 50_000, on: "2026-11-05", .rent, of: flat, in: usage)
        try save(.expense, 4_000, on: "2026-11-10", .cleaning, of: flat, in: usage)
        try save(.expense, 6_000, on: "2026-11-10", .utilities, of: flat, in: usage)
        return (usage, flat)
    }
    
    private func save(_ kind: AssetEntryKind, _ amount: Decimal, on day: String, _ category: AssetEntryCategory,
                      of asset: Asset, code: String = "RUB", in usage: Usage) throws {
        try usage.entries.save(Fixture.entry(kind, amount, on: day, category: category, code: code, assetID: asset.id))
    }
}
