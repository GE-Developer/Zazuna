//
//  ShareColorTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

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
