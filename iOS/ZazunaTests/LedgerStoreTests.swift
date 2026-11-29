//
//  LedgerStoreTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import CoreData
import Foundation
import Testing

@MainActor
struct AssetEntryStoreTests {
    private let stack = memoryStack()
    
    private func asset(_ name: String, minutesAgo: Double = 0) -> Asset {
        var asset = Asset(name: name, amount: 1_000_000, currencyCode: "RUB", category: .realEstate)
        asset.createdAt = Date(timeIntervalSinceNow: -minutesAgo * 60)
        return asset
    }
    
    private func stores() -> (assets: AssetStore, entries: AssetEntryStore) {
        let assets = AssetStore(stack: stack)
        return (assets, AssetEntryStore(stack: stack, assetStore: assets))
    }
    
    private func count(_ entity: String) throws -> Int {
        try stack.context.count(for: NSFetchRequest<NSManagedObject>(entityName: entity))
    }
    
    @Test func entrySurvivesAReloadWithAllFields() throws {
        let (assets, entries) = stores()
        let flat = asset("Квартира")
        try assets.save(flat)
        
        var entry = Fixture.entry(.income, Decimal(string: "500.5")!, on: "2026-11-26", category: .rent, code: "USD", assetID: flat.id)
        entry.assetAmount = 45_045
        entry.assetCode = "RUB"
        entry.note = "Аренда за декабрь"
        try entries.save(entry)
        
        let loaded = try #require(AssetEntryStore(stack: stack, assetStore: assets).entry(id: entry.id))
        
        #expect(loaded == entry)
    }
    
    @Test func entriesBelongToTheirAssetNewestFirst() throws {
        let (assets, entries) = stores()
        let flat = asset("Квартира", minutesAgo: 10)
        let car = asset("Машина")
        try assets.save(flat)
        try assets.save(car)
        
        try entries.save(Fixture.entry(.expense, 1, on: "2026-11-01", assetID: flat.id, minutesAgo: 3))
        try entries.save(Fixture.entry(.expense, 2, on: "2026-11-20", assetID: flat.id, minutesAgo: 2))
        try entries.save(Fixture.entry(.expense, 3, on: "2026-11-20", assetID: flat.id, minutesAgo: 1))
        try entries.save(Fixture.entry(.expense, 4, on: "2026-11-25", assetID: car.id))
        
        #expect(entries.entries(of: flat.id).map(\.amount) == [3, 2, 1])
        #expect(entries.storedCount(of: car.id) == 1)
    }
    
    @Test func editingKeepsOneRecordAndRefreshesTheCache() throws {
        let (assets, entries) = stores()
        let flat = asset("Квартира")
        try assets.save(flat)
        
        var entry = Fixture.entry(.expense, 2_500, category: .cleaning, assetID: flat.id)
        try entries.save(entry)
        #expect(entries.entries(of: flat.id).map(\.amount) == [2_500])
        
        let revision = entries.revision
        entry.amount = 3_000
        entry.kind = .income
        try entries.save(entry)
        
        #expect(entries.revision > revision)
        #expect(entries.entries(of: flat.id).map(\.amount) == [3_000])
        #expect(entries.entries(of: flat.id).first?.kind == .income)
        #expect(entries.lastSaved?.amount == 3_000)
        #expect(try count("AssetEntryEntity") == 1)
    }
    
    @Test func deleteRemovesOnlyThatEntry() throws {
        let (assets, entries) = stores()
        let flat = asset("Квартира")
        try assets.save(flat)
        let first = Fixture.entry(.expense, 1, assetID: flat.id)
        let second = Fixture.entry(.expense, 2, assetID: flat.id)
        try entries.save(first)
        try entries.save(second)
        
        let revision = entries.revision
        try entries.delete(first)
        
        #expect(entries.revision > revision)
        #expect(entries.entries(of: flat.id).map(\.id) == [second.id])
        #expect(entries.entry(id: first.id) == nil)
    }
    
    @Test func deletingTheAssetDeletesItsEntries() throws {
        let (assets, entries) = stores()
        let flat = asset("Квартира", minutesAgo: 10)
        let car = asset("Машина")
        try assets.save(flat)
        try assets.save(car)
        try (1...3).forEach { try entries.save(Fixture.entry(.expense, Decimal($0), assetID: flat.id)) }
        try entries.save(Fixture.entry(.expense, 9, assetID: car.id))
        #expect(entries.storedCount(of: flat.id) == 3)
        
        try assets.delete(flat)
        entries.refresh()
        
        #expect(entries.storedCount(of: flat.id) == 0)
        #expect(entries.storedCount(of: car.id) == 1)
        #expect(try count("AssetEntryEntity") == 1)
    }
    
    @Test func savingWithoutTheAssetThrows() throws {
        let (_, entries) = stores()
        
        #expect(throws: (any Error).self) {
            try entries.save(Fixture.entry(.expense, 1))
        }
        #expect(try count("AssetEntryEntity") == 0)
    }
    
    @Test func lockedAssetHidesItsEntriesWithoutDeletingThem() throws {
        let (assets, entries) = stores()
        let open = asset("Квартира", minutesAgo: 10)
        let locked = asset("Машина")
        try assets.save(open)
        try assets.save(locked)
        let hidden = Fixture.entry(.income, 5_000, assetID: locked.id)
        try entries.save(hidden)
        try entries.save(Fixture.entry(.income, 7_000, assetID: open.id))
        
        #expect(assets.lockedAssets.map(\.id) == [locked.id])
        #expect(entries.entries(of: locked.id).isEmpty)
        #expect(entries.entry(id: hidden.id) == nil)
        #expect(entries.storedCount(of: locked.id) == 1)
        #expect(entries.entries(of: open.id).map(\.amount) == [7_000])
    }
    
    @Test func entriesOfALockedAssetComeBackWhenItIsAvailableAgain() throws {
        let (assets, entries) = stores()
        let open = asset("Квартира", minutesAgo: 10)
        let locked = asset("Машина")
        try assets.save(open)
        try assets.save(locked)
        let entry = Fixture.entry(.income, 5_000, assetID: locked.id)
        try entries.save(entry)
        #expect(entries.entries(of: locked.id).isEmpty)
        
        try assets.delete(open)
        
        #expect(assets.assets.map(\.id) == [locked.id])
        #expect(entries.entries(of: locked.id).map(\.id) == [entry.id])
        #expect(entries.entry(id: entry.id)?.amount == 5_000)
    }
    
    @Test func unknownCategoryAndKindFallBackToOtherExpense() throws {
        let (assets, entries) = stores()
        let flat = asset("Квартира")
        try assets.save(flat)
        let entry = Fixture.entry(.income, 1, category: .rent, assetID: flat.id)
        try entries.save(entry)
        
        let entity = try #require(try stack.first(AssetEntryEntity.self, id: entry.id))
        entity.category = "future"
        entity.kind = "future"
        try stack.save()
        entries.refresh()
        
        #expect(entries.entry(id: entry.id)?.category == .other)
        #expect(entries.entry(id: entry.id)?.kind == .expense)
    }
}

@MainActor
struct LedgerQAStoreTests {
    private let stack = memoryStack()
    
    private func flat(minutesAgo: Double = 0) -> Asset {
        var asset = Asset(name: "Квартира", amount: 1_000_000, currencyCode: "RUB", category: .realEstate)
        asset.createdAt = Date(timeIntervalSinceNow: -minutesAgo * 60)
        return asset
    }
    
    @Test func ledgerReadsItsDaysAgainAfterATimeZoneChangeLikeTheSpendJournal() throws {
        let spends = SpendStore(stack: stack)
        let assets = AssetStore(stack: stack)
        let entries = AssetEntryStore(stack: stack, assetStore: assets)
        let asset = flat()
        try assets.save(asset)
        try entries.save(Fixture.entry(.expense, 1, on: "2026-11-01", assetID: asset.id))
        try spends.save(Fixture.record(.spending, 1, on: "2026-11-01"))
        _ = entries.entries(of: asset.id)
        _ = spends.spends(inMonthOf: Fixture.day("2026-11-01"))
        let spendRevision = spends.revision
        let entryRevision = entries.revision
        
        NotificationCenter.default.post(name: .NSSystemTimeZoneDidChange, object: nil)
        
        #expect(spends.revision > spendRevision)
        #expect(entries.revision > entryRevision)
    }
    
    @Test func changingTheAssetCurrencyKeepsEveryEntryAndItsSnapshot() throws {
        let assets = AssetStore(stack: stack)
        let entries = AssetEntryStore(stack: stack, assetStore: assets)
        var asset = flat()
        try assets.save(asset)
        var entry = Fixture.entry(.income, 900, category: .rent, code: "USD", assetID: asset.id)
        entry.assetAmount = 81_000
        entry.assetCode = "RUB"
        try entries.save(entry)
        
        asset.currencyCode = "EUR"
        try assets.save(asset)
        
        #expect(assets.assets.map(\.currencyCode) == ["EUR"])
        #expect(entries.entries(of: asset.id) == [entry])
        #expect(try stack.count(of: AssetEntryEntity.self) == 1)
    }
    
    @Test func editingAnAssetKeepsOneRecordAndItsPlaceAmongLockedOnes() throws {
        let assets = AssetStore(stack: stack)
        var first = flat(minutesAgo: 10)
        var second = flat()
        second.name = "Машина"
        try assets.save(first)
        try assets.save(second)
        
        first.name = "Дача"
        first.amount = 2_000_000
        try assets.save(first)
        second.note = "Новая"
        try assets.save(second)
        
        #expect(assets.assets.map(\.name) == ["Дача"])
        #expect(assets.lockedAssets.map(\.note) == ["Новая"])
        #expect(try stack.count(of: AssetEntity.self) == 2)
        #expect(assets.lastAdded?.name == "Машина")
    }
    
    @Test func everythingSurvivesARealFileAndANewStack() throws {
        let url = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString).appending(path: "Store.sqlite")
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let firstStack = CoreDataStack(storeURL: url)
        let assets = AssetStore(stack: firstStack)
        var asset = Asset(name: "Вклад", amount: Decimal(string: "15000.75")!, currencyCode: "USD", category: .deposits, customIcon: .card, note: "Тинькофф")
        asset.createdAt = Date(timeIntervalSinceReferenceDate: 800_000_000.25)
        try assets.save(asset)
        var withoutRate = Fixture.entry(.income, Decimal(string: "120.5")!, on: "2026-11-26", category: .interest, code: "GEL", assetID: asset.id)
        withoutRate.assetCode = "USD"
        withoutRate.note = "Проценты\nза ноябрь"
        try AssetEntryStore(stack: firstStack, assetStore: assets).save(withoutRate)
        
        let secondStack = CoreDataStack(storeURL: url)
        let reloadedAssets = AssetStore(stack: secondStack)
        let reloaded = AssetEntryStore(stack: secondStack, assetStore: reloadedAssets)
        
        #expect(reloadedAssets.assets == [asset])
        #expect(reloaded.entries(of: asset.id) == [withoutRate])
        #expect(reloaded.entry(id: withoutRate.id)?.assetAmount == nil)
    }
}
