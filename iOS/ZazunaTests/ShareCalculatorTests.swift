//
//  ShareCalculatorTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

struct ShareCalculatorTests {
    private let calculator = ShareCalculator()
    
    @Test func fiveOrFewerSlicesAreKeptByAmount() {
        let shares = calculator.shares([Fixture.slice("b", 30), Fixture.slice("a", 50), Fixture.slice("c", 20)], otherTitle: "Other")
        
        #expect(shares.map(\.id) == ["a", "b", "c"])
        #expect(shares.map(\.percent) == [50, 30, 20])
        #expect(shares.filter(\.isOther).isEmpty)
    }
    
    @Test func exactlyTwelveSlicesHaveNoOther() {
        let slices = (1...12).map { Fixture.slice("\($0)", Decimal($0)) }
        let shares = calculator.shares(slices, otherTitle: "Other")
        
        #expect(shares.count == ShareColor.paletteSize)
        #expect(shares.filter(\.isOther).isEmpty)
    }
    
    @Test func thirteenOrMoreSlicesKeepTopElevenAndGroupTheRest() {
        let amounts = (1...13).reversed().map { $0 * 10 }
        let shares = calculator.shares(amounts.map { Fixture.slice("\($0)", Decimal($0)) }, otherTitle: "Other")
        
        #expect(shares.map(\.id) == amounts.prefix(11).map { "\($0)" } + [CostShare.otherID])
        #expect(shares.last?.amount == 30)
        #expect(shares.last?.title == "Other")
    }
    
    @Test func uncategorizedSliceAlwaysGoesLast() {
        let slices = [Fixture.slice(CostShare.otherID, 90), Fixture.slice("a", 5), Fixture.slice("b", 5)]
        let shares = calculator.shares(slices, otherTitle: "Other")
        
        #expect(shares.map(\.id) == ["a", "b", CostShare.otherID])
        #expect(shares.last?.amount == 90)
    }
    
    @Test func zeroAndNegativeSlicesAreIgnored() {
        let shares = calculator.shares([Fixture.slice("a", 0), Fixture.slice("b", -5), Fixture.slice("c", 10)], otherTitle: "Other")
        
        #expect(shares.map(\.id) == ["c"])
        #expect(shares.first?.percent == 100)
    }
    
    @Test func equalAmountsAreOrderedByTitle() {
        let shares = calculator.shares([Fixture.slice("2", 10, title: "Кафе"), Fixture.slice("1", 10, title: "Аптека")], otherTitle: "Other")
        
        #expect(shares.map(\.title) == ["Аптека", "Кафе"])
    }
    
    @Test(arguments: [
        [Decimal(1), 1, 1],
        [1, 1, 1, 1, 1, 1, 1],
        [333, 333, 334],
        [0.5, 99.5],
        [7, 13, 29, 51],
        [1, 2, 3, 4, 5, 6, 7, 8, 9]
    ])
    func percentsAlwaysAddUpToOneHundred(amounts: [Decimal]) {
        let shares = calculator.shares(amounts.enumerated().map { Fixture.slice("\($0.offset)", $0.element) }, otherTitle: "Other")
        
        #expect(shares.map(\.percent).reduce(0, +) == 100)
    }
    
    @Test func largestRemainderGivesTheSpareUnitToTheFirstTie() {
        let shares = calculator.shares([Fixture.slice("a", 1), Fixture.slice("b", 1), Fixture.slice("c", 1)], otherTitle: "Other")
        
        #expect(shares.map(\.percent) == [34, 33, 33])
    }
    
    @Test func noPositiveSlicesGiveNoShares() {
        #expect(calculator.shares([Fixture.slice("a", 0)], otherTitle: "Other").isEmpty)
    }
}

struct PercentFormatterTests {
    private let formatter = PercentFormatter(locale: Locale(identifier: "en_US"))
    
    private func share(percent: Int, fraction: Double) -> CostShare {
        CostShare(id: "a", title: "A", color: .category(index: 0), amount: 1, fraction: fraction, percent: percent)
    }
    
    @Test func tinyShareIsShownAsLessThanOnePercent() {
        #expect(formatter.string(for: share(percent: 0, fraction: 0.004)) == "<1%")
    }
    
    @Test func almostWholeShareIsShownAsMoreThanNinetyNinePercent() {
        #expect(formatter.string(for: share(percent: 100, fraction: 0.996)) == ">99%")
    }
    
    @Test func regularShareIsShownAsIs() {
        #expect(formatter.string(for: share(percent: 37, fraction: 0.37)) == "37%")
        #expect(formatter.string(for: share(percent: 100, fraction: 1)) == "100%")
    }
}

struct QAShareGroupTests {
    private let calculator = ShareCalculator()
    
    private func group(_ slices: [ShareCalculator.Slice]) -> ShareGroup {
        ShareGroup(shares: calculator.shares(slices, otherTitle: "Other"))
    }
    
    @Test func otherShareHoldsUncategorizedFoldedAndUnlistedCategories() throws {
        let named = "abcdefghijkl".enumerated().map { Fixture.slice(String($0.element), Decimal(120 - $0.offset * 10)) }
        let group = group(named + [Fixture.slice(CostShare.otherID, 5)])
        let other = try #require(group.shares.last)
        let a = try #require(group.shares.first)
        
        #expect(group.shares.count == ShareColor.paletteSize)
        #expect(other.isOther)
        #expect(other.amount == 15)
        #expect(group.contains(nil, in: other))
        #expect(group.contains("l", in: other))
        #expect(!group.contains("k", in: other))
        #expect(group.contains("never-seen", in: other))
        #expect(!group.contains("a", in: other))
        #expect(group.contains("a", in: a))
        #expect(!group.contains(nil, in: a))
    }
    
    @Test func sharesAddUpToTheTotalAndPercentsToAHundred() {
        let slices = (1...15).map { Fixture.slice("c\($0)", Decimal($0 * 7)) } + [Fixture.slice(CostShare.otherID, 3)]
        let shares = calculator.shares(slices, otherTitle: "Other")
        let total = slices.reduce(Decimal(0)) { $0 + $1.amount }
        
        #expect(shares.count == ShareColor.paletteSize)
        #expect(shares.reduce(Decimal(0)) { $0 + $1.amount } == total)
        #expect(shares.reduce(0) { $0 + $1.percent } == 100)
    }
    
    @Test func focusNeedsAtLeastTwoShares() {
        let single = group([Fixture.slice("a", 10)])
        let pair = group([Fixture.slice("a", 10), Fixture.slice("b", 5)])
        
        #expect(single.share(id: "a") == nil)
        #expect(pair.share(id: "b")?.id == "b")
        #expect(pair.share(id: "gone") == nil)
    }
}

@MainActor
private struct ChipBench {
    let stack: CoreDataStack
    let categories: CategoryStore
    let payments: PaymentStore
    let assets: AssetStore
    
    static let today = Fixture.day("2026-11-29")
    static let otherTitle = "Прочее"
    
    var all: [Payment] {
        payments.payments + payments.lockedPayments
    }
    
    init() {
        stack = CoreDataStack(storeURL: URL(filePath: "/dev/null"), upgrades: DataUpgrade.allCases)
        categories = CategoryStore(stack: stack)
        payments = PaymentStore(stack: stack)
        assets = AssetStore(stack: stack)
    }
    
    func addSubscriptionsInFiveCategories() throws {
        try add("Netflix", 15, category: .entertainment)
        try add("Spotify", 12, category: .entertainment)
        try add("Notion Plus", 10, category: .productivity)
        try add("Dropbox Plus", 12, category: .cloud)
        try add("Strava", 12, category: .fitness)
        try add("The New York Times", 25, category: .lifestyle)
    }
    
    func addEssentialsInFiveCategories() throws {
        try add("Rent", 2_150, kind: .expense, category: .housing)
        try add("Electricity", 86, kind: .expense, category: .utilities)
        try add("Internet", 65, kind: .expense, category: .communication)
        try add("Phone Plan", 45, kind: .expense, category: .communication)
        try add("Health Insurance", 280, kind: .expense, category: .insurance)
        try add("Student Loan", 310, kind: .expense, category: .loans)
    }
    
    func addAssetsInSixCategories() throws {
        let assets: [(String, Decimal, AssetCategory)] = [
            ("Home", 420_000, .realEstate), ("Index Funds", 46_200, .securities), ("Tesla Model 3", 27_500, .vehicles),
            ("High-Yield Savings", 18_400, .deposits), ("Bitcoin", 9_800, .crypto), ("Euro Cash", 1_200, .cash)
        ]
        
        for (name, amount, category) in assets {
            try self.assets.save(Asset(name: name, amount: amount, currencyCode: "USD", category: category))
        }
    }
    
    func payment(_ name: String) throws -> Payment {
        try #require(all.first { $0.name == name })
    }
    
    func preset(_ preset: DefaultCategory) throws -> PaymentCategory {
        try #require(categories.category(for: preset))
    }
    
    @discardableResult
    func add(_ name: String, _ amount: Decimal?, kind: PaymentKind = .subscription, first: String = "2026-01-15", last: String? = nil, category: DefaultCategory? = nil) throws -> Payment {
        var payment = Fixture.payment(name: name, kind: kind, amount: amount, code: "USD", first: first, last: last)
        payment.categoryID = try category.map { try preset($0).id }
        try payments.save(payment)
        return payment
    }
    
    func move(_ name: String, to categoryID: UUID?) throws {
        var payment = try payment(name)
        payment.categoryID = categoryID
        try payments.save(payment)
    }
    
    func header(_ kind: PaymentKind = .subscription, mode: CostMode = .timeAdjusted) -> ShareGroup {
        let active = all.filter { $0.kind == kind && !$0.isArchived }
        let totals = TotalsCalculator(calendar: Fixture.calendar)
        let summary = { (list: [Payment]) in
            totals.summary(of: list, mode: mode, period: .month, today: Self.today, convert: Fixture.sameCurrency)
        }
        let slices: [ShareCalculator.Slice] = Dictionary(grouping: active) { categories.category(of: $0) }.map { category, list in
            (
                id: category?.id.uuidString ?? CostShare.otherID,
                title: category?.title ?? Self.otherTitle,
                color: ShareColor.category(index: category?.colorIndex),
                amount: summary(list).amount
            )
        }
        
        return ShareGroup(shares: ShareCalculator().shares(slices, otherTitle: Self.otherTitle), summary: summary(active))
    }
    
    func chipIDs(_ kind: PaymentKind = .subscription, mode: CostMode = .timeAdjusted) -> [String] {
        header(kind, mode: mode).shares.map(\.id)
    }
    
    func assetChips() -> [CostShare] {
        let values = AssetCalculator().values(of: assets.assets + assets.lockedAssets, convert: Fixture.sameCurrency)
        let slices: [ShareCalculator.Slice] = Dictionary(grouping: values, by: \.asset.category).map { category, values in
            (
                id: category == .other ? CostShare.otherID : category.id,
                title: category.title,
                color: ShareColor.asset(category),
                amount: values.reduce(0) { $0 + $1.amount }
            )
        }
        
        return ShareCalculator().shares(slices, otherTitle: AssetCategory.other.title)
    }
}

@MainActor
struct HeaderChipScenarioTests {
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
        let reopened = PaymentStore(stack: bench.stack)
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
    
    @Test func varyingAmountSubscriptionGetsNoChipAndIsOnlyCountedAsVaries() throws {
        let bench = ChipBench()
        let entertainment = try bench.preset(.entertainment)
        try bench.add("Netflix", 500, category: .entertainment)
        try bench.add("Patreon", nil, category: .home)
        try bench.move("Patreon", to: try bench.preset(.social).id)
        let header = bench.header()
        
        #expect(header.shares.map(\.id) == [entertainment.id.uuidString])
        #expect(header.summary.unpricedCount == 1)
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
}

struct ShareColorClashTests {
    private let calculator = ShareCalculator()
    
    private func slice(_ id: String, _ amount: Decimal, slot: Int?) -> ShareCalculator.Slice {
        (id: id, title: id, color: .category(index: slot), amount: amount)
    }
    
    @Test func laterShareWithATakenSlotGetsTheFirstUnclaimedSlot() {
        let shares = calculator.shares([
            slice("a", 40, slot: 2), slice("b", 30, slot: 2), slice("c", 20, slot: 0), slice(CostShare.otherID, 10, slot: nil)
        ], otherTitle: "Other")
        
        #expect(shares.map(\.color) == [2, 1, 0, nil].map { ShareColor.category(index: $0) })
    }
    
    @Test func reassignedShareSkipsSlotsThatLaterSharesUse() {
        let shares = calculator.shares([
            slice("a", 40, slot: 5), slice("b", 30, slot: 5), slice("c", 20, slot: 0), slice("d", 10, slot: 1)
        ], otherTitle: "Other")
        
        #expect(shares.map(\.color) == [5, 2, 0, 1].map { ShareColor.category(index: $0) })
    }
    
    @Test func twelveSharesOnOneSlotGetTwelveDifferentColours() {
        let shares = calculator.shares((1...12).map { slice("\($0)", Decimal(100 - $0), slot: 0) }, otherTitle: "Other")
        
        #expect(Set(shares.map(\.color)).count == ShareColor.paletteSize)
        #expect(shares.first?.color == .category(index: 0))
        #expect(shares.filter { $0.color == .category(index: nil) }.isEmpty)
    }
    
    @Test func foldedOtherStaysGreyAndNamedSharesStayDistinct() {
        let shares = calculator.shares((1...14).map { slice("\($0)", Decimal(100 - $0), slot: $0 % 3) }, otherTitle: "Other")
        let named = shares.filter { !$0.isOther }
        
        #expect(shares.last?.color == .category(index: nil))
        #expect(Set(named.map(\.color)).count == named.count)
        #expect(named.filter { $0.color == .category(index: nil) }.isEmpty)
    }
    
    @Test func toneColoursAreLeftAlone() {
        let shares = calculator.shares(inOrder: [
            (id: "a", title: "A", color: .tone(.peach), amount: 2),
            (id: "b", title: "B", color: .tone(.peach), amount: 1)
        ])
        
        #expect(shares.map(\.color) == [.tone(.peach), .tone(.peach)])
    }
}

@MainActor
struct HeaderChipColourTests {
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

@MainActor
struct ShareColorLookupTests {
    private let calculator = ShareCalculator()
    
    private func slice(_ id: String, _ amount: Decimal, _ color: ShareColor) -> ShareCalculator.Slice {
        (id: id, title: id, color: color, amount: amount)
    }
    
    @Test func lookupGivesTheChipColourOfACategoryThatWasReassigned() {
        let group = ShareGroup(shares: calculator.shares([
            slice("a", 40, .category(index: 2)), slice("b", 30, .category(index: 2))
        ], otherTitle: "Other"))
        
        #expect(group.color(of: "a", or: .category(index: 2)) == .category(index: 2))
        #expect(group.color(of: "b", or: .category(index: 2)) == group.shares[1].color)
        #expect(group.color(of: "b", or: .category(index: 2)) != .category(index: 2))
    }
    
    @Test func foldedAndUnlistedCategoriesTakeTheGreyOfOther() {
        let slices = (0..<13).map { slice("c\($0)", Decimal(100 - $0), .category(index: $0 % 12)) }
        let group = ShareGroup(shares: calculator.shares(slices, otherTitle: "Other"))
        let grey = ShareColor.category(index: nil)
        
        #expect(group.shares.last?.isOther == true)
        #expect(group.color(of: "c12", or: .category(index: 0)) == grey)
        #expect(group.color(of: "c11", or: .category(index: 11)) == grey)
        #expect(group.color(of: nil, or: .category(index: 4)) == grey)
        #expect(group.color(of: "never-seen", or: .category(index: 7)) == grey)
        #expect(group.color(of: "c0", or: grey) == .category(index: 0))
    }
    
    @Test func withoutOtherAShareLessCategoryKeepsItsOwnColour() {
        let group = ShareGroup(shares: calculator.shares([slice("a", 40, .category(index: 2)), slice("b", 30, .category(index: 5))], otherTitle: "Other"))
        
        #expect(group.color(of: "paused", or: .category(index: 9)) == .category(index: 9))
        #expect(group.color(of: nil, or: .category(index: nil)) == .category(index: nil))
        #expect(group.color(of: "b", or: .category(index: 9)) == .category(index: 5))
    }
    
    @Test func customCategoryRowsAndSectionsMatchTheirChips() throws {
        let bench = ChipBench()
        var ids: [UUID] = []
        
        for (index, name) in ["Хобби", "Дети", "Учёба", "Архив"].enumerated() {
            let id = try bench.categories.add(name: name, kind: .subscription)
            try bench.add("Подписка \(index)", Decimal(400 - index * 100))
            try bench.move("Подписка \(index)", to: id)
            ids.append(id)
        }
        
        var paused = try bench.payment("Подписка 3")
        paused.togglePause(today: ChipBench.today)
        try bench.payments.save(paused)
        
        let group = bench.header()
        let archive = try #require(bench.categories.category(id: ids[3]))
        
        for share in group.shares {
            let category = try #require(bench.categories.category(id: UUID(uuidString: share.id)))
            #expect(group.color(of: share.id, or: .category(index: category.colorIndex)) == share.color)
        }
        
        #expect(group.shares.count == 3)
        #expect(group.color(of: archive.id.uuidString, or: .category(index: archive.colorIndex)) == .category(index: archive.colorIndex))
    }
    
    @Test func goalRowsTakeTheirChipColourAndNeverTheSkippedSlots() {
        let ids = (0..<10).map { "goal\($0)" }
        let group = ShareGroup(shares: calculator.shares(
            ids.enumerated().map { slice($1, Decimal(1_000 - $0 * 10), .goal($0)) },
            otherTitle: "Others",
            excluding: ShareColor.goalExcluded
        ))
        let rows = ids.enumerated().map { group.color(of: $1, or: .goal($0)) }
        let excluded = ShareColor.goalExcluded.map { ShareColor.category(index: $0) }
        
        #expect(ShareColor.goal(9) == ShareColor.goal(0))
        #expect(rows == group.shares.map(\.color))
        #expect(rows.prefix(9).map { $0 } == (0..<9).map { ShareColor.goal($0) })
        #expect(Set(rows).count == 9)
        #expect(rows.filter { excluded.contains($0) }.isEmpty)
    }
}

@MainActor
struct ResolvedCategoryColourTests {
    private let calculator = ShareCalculator()
    
    private func shares(_ categories: [PaymentCategory], amounts: [Decimal]) -> [CostShare] {
        let slices: [ShareCalculator.Slice] = zip(categories, amounts).map { category, amount in
            (id: category.id.uuidString, title: category.title, color: .category(index: category.colorIndex), amount: amount)
        }
        return calculator.shares(slices, otherTitle: "Прочее")
    }
    
    @Test func customCategoriesTakeTheFirstFreeSlotsInSortOrderAndKeepThemAfterReload() throws {
        let stack = Fixture.seededStack()
        let store = CategoryStore(stack: stack)
        let ids = try ["Хобби", "Дети", "Учёба"].map { try store.add(name: $0, kind: .subscription) }
        let presets = Set(DefaultCategory.presets(for: .subscription).map(\.colorIndex))
        let colors = ids.compactMap { store.category(id: $0)?.colorIndex }
        let reloaded = CategoryStore(stack: stack)
        
        #expect(colors == [3, 7, 0])
        #expect(presets.isDisjoint(with: colors.prefix(2)))
        #expect(ids.compactMap { reloaded.category(id: $0)?.colorIndex } == colors)
        #expect(store.category(for: .food)?.colorIndex == DefaultCategory.food.colorIndex)
    }
    
    @Test func customIncomeCategoriesSkipTheRedSlot() throws {
        let store = CategoryStore(stack: Fixture.seededStack())
        let ids = try ["Аренда", "Стипендия", "Пенсия", "Алименты"].map { try store.add(name: $0, kind: .income) }
        
        #expect(ids.compactMap { store.category(id: $0)?.colorIndex } == [1, 5, 8, 0])
    }
    
    @Test func kindsAreResolvedSeparatelyAndTwelveCategoriesNeverRepeat() {
        let customs = (0..<12).map { PaymentCategory(customName: "Своя \($0)", kind: .spending, sortOrder: $0) }
        let other = PaymentCategory(customName: "Другая", kind: .expense, sortOrder: 0)
        let resolved = PaymentCategory.resolvingColors(customs + [other])
        
        #expect(resolved.prefix(12).map(\.colorIndex) == Array(0..<12))
        #expect(resolved.last?.colorIndex == 0)
        #expect(resolved.map(\.id) == (customs + [other]).map(\.id))
    }
    
    @Test func categoryColourDoesNotChangeBetweenMonths() throws {
        let store = CategoryStore(stack: Fixture.seededStack())
        let ids = try ["Хобби", "Дети"].map { try store.add(name: $0, kind: .subscription) }
        let categories = try ids.map { try #require(store.category(id: $0)) } + [try #require(store.category(for: .food))]
        let october = shares(categories, amounts: [300, 200, 100])
        let november = shares(categories, amounts: [100, 200, 300])
        
        for category in categories {
            let id = category.id.uuidString
            #expect(october.first { $0.id == id }?.color == .category(index: category.colorIndex))
            #expect(november.first { $0.id == id }?.color == .category(index: category.colorIndex))
        }
    }
    
    @Test func trendsIncomeChipsAndRowsUseTheResolvedColours() throws {
        let store = CategoryStore(stack: Fixture.seededStack())
        let ids = try ["Аренда", "Стипендия", "Пенсия"].map { try store.add(name: $0, kind: .income) }
        let factory = TrendsItemFactory(
            code: "RUB",
            categories: store.categories,
            formatter: CashflowFormatter(calendar: Fixture.calendar, locale: Locale(identifier: "ru_RU"))
        )
        var month = FlowMonth(start: Fixture.day("2026-11-01"))
        month.amounts = Dictionary(uniqueKeysWithValues: ids.enumerated().map { (FlowKey(kind: .income, categoryID: $1), Decimal(100 + $0 * 100)) })
        month.income = CostSummary(amount: 600)
        let content = factory.content(of: [month], lockedCount: 0, selection: nil, side: .income, focusID: nil, selectedKey: nil, today: Fixture.day("2026-11-27"))
        
        for id in ids {
            let color = ShareColor.category(index: try #require(store.category(id: id)).colorIndex)
            #expect(content.shares.first { $0.id == id.uuidString }?.color == color)
            #expect(content.rows.first { $0.key.categoryID == id }?.color == color)
        }
    }
    
    @Test func equalAmountsAndTitlesAreOrderedByIDWhateverTheInputOrder() {
        let slices: [ShareCalculator.Slice] = ["b", "a", "c"].map { (id: $0, title: "Одно имя", color: .category(index: 0), amount: 10) }
        let first = calculator.shares(slices, otherTitle: "Other")
        let second = calculator.shares(slices.reversed(), otherTitle: "Other")
        
        #expect(first.map(\.id) == ["a", "b", "c"])
        #expect(first == second)
        #expect(first.map(\.color) == [0, 1, 2].map { ShareColor.category(index: $0) })
    }
}
