//
//  HeaderChipTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
struct HeaderChipTests {
    @Test func editedCategoryReachesTheHeaderChipsRightAfterSave() throws {
        let bench = ChipBench()
        let entertainment = try bench.preset(.entertainment)
        let cloud = try bench.preset(.cloud)
        let food = try bench.preset(.food)
        try bench.add("Netflix", 500, category: .entertainment)
        try bench.add("Spotify", 300, category: .entertainment)
        try bench.add("Dropbox", 200, category: .cloud)
        
        #expect(bench.chipIDs() == [entertainment, cloud].map(\.id.uuidString))
        
        try bench.move("Spotify", to: food.id)
        
        let spotify = try bench.payment("Spotify")
        #expect(spotify.categoryID == food.id)
        let reopened = PaymentStore(stack: bench.stack, purchases: Fixture.purchases())
        #expect((reopened.payments + reopened.lockedPayments).first { $0.name == "Spotify" }?.categoryID == food.id)
        #expect(bench.chipIDs() == [entertainment, food, cloud].map(\.id.uuidString))
    }
    
    @Test func categoryCreatedFromTheFormGetsItsOwnChip() throws {
        let bench = ChipBench()
        let entertainment = try bench.preset(.entertainment)
        try bench.add("Netflix", 500, category: .entertainment)
        try bench.add("Spotify", 300, category: .entertainment)
        let hobby = try bench.categories.add(name: "Хобби", kind: .subscription)
        try bench.move("Spotify", to: hobby)
        let chips = bench.header().shares
        
        #expect(chips.map(\.id) == [entertainment.id.uuidString, hobby.uuidString])
        #expect(chips.last?.title == "Хобби")
        #expect(chips.filter(\.isOther).isEmpty)
    }
    
    @Test func shareCacheIsRebuiltWhenOnlyTheCategoryChanges() throws {
        let bench = ChipBench()
        try bench.add("Netflix", 500, category: .entertainment)
        let cache = KeyedCache<Int>()
        var builds = 0
        let key = { [bench.all.filter { !$0.isArchived } as AnyHashable, bench.categories.categories as AnyHashable] }
        
        _ = cache.value(for: key()) { builds += 1; return builds }
        _ = cache.value(for: key()) { builds += 1; return builds }
        try bench.move("Netflix", to: try bench.preset(.food).id)
        _ = cache.value(for: key()) { builds += 1; return builds }
        
        #expect(builds == 2)
    }
    
    @Test func tinyAmountStillGetsAChipWhileThereAreFiveCategoriesOrFewer() throws {
        let bench = ChipBench()
        let social = try bench.preset(.social)
        try bench.add("Netflix", 1_000, category: .entertainment)
        try bench.add("Notion", 800, category: .productivity)
        try bench.add("Telegram", 1, category: .home)
        try bench.move("Telegram", to: social.id)
        let chips = bench.header().shares
        
        #expect(chips.last?.id == social.id.uuidString)
        #expect(chips.last?.percent == 0)
        #expect(chips.last.map { $0.fraction > 0 } == true)
    }
    
    @Test func varyingAmountSubscriptionGetsNoChip() throws {
        let bench = ChipBench()
        let entertainment = try bench.preset(.entertainment)
        try bench.add("Netflix", 500, category: .entertainment)
        try bench.add("Patreon", nil, category: .home)
        try bench.move("Patreon", to: try bench.preset(.social).id)
        let header = bench.header()
        
        #expect(header.shares.map(\.id) == [entertainment.id.uuidString])
        #expect(header.summary.amount == 500)
    }
    
    @Test func pausedAndEndedSubscriptionsGetNoChip() throws {
        let bench = ChipBench()
        let entertainment = try bench.preset(.entertainment)
        try bench.add("Netflix", 500, category: .entertainment)
        try bench.add("Strava", 300, category: .fitness)
        try bench.add("Kinopoisk", 200, last: "2026-05-15", category: .entertainment)
        var strava = try bench.payment("Strava")
        strava.togglePause(today: ChipBench.today)
        try bench.payments.save(strava)
        try bench.move("Kinopoisk", to: try bench.preset(.cloud).id)
        
        #expect(bench.chipIDs() == [entertainment.id.uuidString])
    }
    
    @Test func stillToPayModeHidesCategoriesAlreadyBilledThisMonth() throws {
        let bench = ChipBench()
        let entertainment = try bench.preset(.entertainment)
        let food = try bench.preset(.food)
        try bench.add("Netflix", 500, first: "2026-01-15", category: .entertainment)
        try bench.add("Spotify", 300, first: "2026-01-30", category: .entertainment)
        try bench.move("Spotify", to: food.id)
        
        #expect(bench.chipIDs(mode: .stillToPay) == [food.id.uuidString])
        #expect(bench.chipIDs(mode: .timeAdjusted) == [entertainment, food].map(\.id.uuidString))
    }
    
    @Test func fiveSubscriptionCategoriesKeepAChipForANewSixthCategory() throws {
        let bench = ChipBench()
        try bench.addSubscriptionsInFiveCategories()
        let food = try bench.preset(.food)
        let cloud = try bench.preset(.cloud)
        let before = bench.header()
        
        #expect(before.shares.count == 5)
        #expect(before.shares.filter(\.isOther).isEmpty)
        
        try bench.move("Spotify", to: food.id)
        let after = bench.header()
        let ids = after.shares.map(\.id)
        
        let spotify = try bench.payment("Spotify")
        #expect(spotify.categoryID == food.id)
        #expect(after.summary.amount == before.summary.amount)
        #expect(after.shares.count == 6)
        #expect(ids.contains(food.id.uuidString))
        #expect(ids.contains(cloud.id.uuidString))
        #expect(after.shares.filter(\.isOther).isEmpty)
    }
    
    @Test func fiveEssentialCategoriesKeepAChipForANewSixthCategory() throws {
        let bench = ChipBench()
        try bench.addEssentialsInFiveCategories()
        let taxes = try bench.preset(.taxes)
        
        #expect(bench.header(.expense).shares.count == 5)
        
        try bench.move("Phone Plan", to: taxes.id)
        let ids = bench.chipIDs(.expense)
        
        #expect(ids.contains(taxes.id.uuidString))
    }
    
    @Test func assetsInSixCategoriesShowEveryCategoryAsAChip() throws {
        let bench = ChipBench()
        try bench.addAssetsInSixCategories()
        let ids = bench.assetChips().map(\.id)
        
        #expect(ids.count == 6)
        #expect(ids.contains(AssetCategory.crypto.id))
        #expect(ids.contains(AssetCategory.cash.id))
    }
    
    @Test func threeCustomSubscriptionCategoriesGetThreeColours() throws {
        let bench = ChipBench()
        
        for (index, name) in ["Хобби", "Дети", "Учёба"].enumerated() {
            let id = try bench.categories.add(name: name, kind: .subscription)
            try bench.add("Подписка \(index)", Decimal(300 - index * 100))
            try bench.move("Подписка \(index)", to: id)
        }
        
        let customs = bench.categories.categories(of: .subscription).filter { $0.customName != nil }
        let hobby = try #require(customs.first { $0.customName == "Хобби" })
        let shares = bench.header().shares
        
        #expect(customs.map(\.colorIndex) == [3, 7, 0])
        #expect(shares.count == 3)
        #expect(Set(shares.map(\.color)).count == 3)
        #expect(shares.first?.color == .category(index: hobby.colorIndex))
        #expect(shares.filter { $0.color == .category(index: nil) }.isEmpty)
    }
    
    @Test func presetColoursStayWhenNothingClashes() throws {
        let bench = ChipBench()
        try bench.addSubscriptionsInFiveCategories()
        let shares = bench.header().shares
        
        for share in shares {
            let category = try #require(bench.categories.category(id: UUID(uuidString: share.id)))
            #expect(share.color == .category(index: category.colorIndex))
        }
        
        #expect(shares.count == 5)
        #expect(Set(shares.map(\.color)).count == shares.count)
    }
}
