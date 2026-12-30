//
//  StoreTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import CoreData
import Foundation
import Testing

@MainActor
struct PaymentStoreTests {
    private let stack = memoryStack()
    
    private func payment(_ name: String, minutesAgo: Double) -> Payment {
        var payment = Fixture.payment(name: name)
        payment.createdAt = Date(timeIntervalSinceNow: -minutesAgo * 60)
        return payment
    }
    
    @Test func editingKeepsOneRecordAndTheFirstLastAdded() throws {
        let store = PaymentStore(stack: stack, purchases: Fixture.purchases())
        var payment = Fixture.payment(name: "Netflix")
        try store.save(payment)
        payment.name = "Netflix Premium"
        try store.save(payment)
        
        #expect(store.payments.map(\.name) == ["Netflix Premium"])
        #expect(store.lastAdded?.name == "Netflix")
    }
    
    @Test func freeVersionLocksEverythingAfterTheTwoOldest() throws {
        let store = PaymentStore(stack: stack, purchases: Fixture.purchases())
        try store.save(payment("Newest", minutesAgo: 1))
        try store.save(payment("Oldest", minutesAgo: 30))
        try store.save(payment("Middle", minutesAgo: 10))
        
        #expect(store.payments.map(\.name) == ["Oldest", "Middle"])
        #expect(store.lockedPayments.map(\.name) == ["Newest"])
        
        let locked = try #require(store.lockedPayments.first)
        
        #expect(store.payment(id: locked.id) == nil)
    }
    
    @Test func reorderKeepsLockedPaymentsLast() throws {
        let store = PaymentStore(stack: stack, purchases: Fixture.purchases())
        let first = payment("First", minutesAgo: 30)
        let second = payment("Second", minutesAgo: 20)
        let locked = payment("Locked", minutesAgo: 10)
        try [first, second, locked].forEach { try store.save($0) }
        
        try store.reorder([second.id, first.id])
        let orders = Dictionary(uniqueKeysWithValues: (store.payments + store.lockedPayments).map { ($0.name, $0.sortOrder) })
        
        #expect(orders == ["Second": 0, "First": 1, "Locked": 2])
    }
    
    @Test func changeThatThrowsInsideSaveIsNotSavedWithTheNextPayment() throws {
        let store = PaymentStore(stack: stack, purchases: Fixture.purchases())
        let failure = CocoaError(.keyValueValidation)
        let first = payment("First", minutesAgo: 30)
        let second = payment("Second", minutesAgo: 20)
        try [first, second].forEach { try store.save($0) }
        
        #expect(throws: failure) {
            try stack.save {
                try stack.first(PaymentEntity.self, id: second.id)?.sortOrder = 0
                throw failure
            }
        }
        try store.save(payment("Third", minutesAgo: 10))
        let orders = Dictionary(uniqueKeysWithValues: (store.payments + store.lockedPayments).map { ($0.name, $0.sortOrder) })
        
        #expect(orders == ["First": 0, "Second": 1, "Third": 2])
    }
    
    @Test func deleteRemovesThePayment() throws {
        let store = PaymentStore(stack: stack, purchases: Fixture.purchases())
        let payment = Fixture.payment()
        try store.save(payment)
        try store.delete(payment)
        
        #expect(store.payments.isEmpty)
        #expect(PaymentStore(stack: stack, purchases: Fixture.purchases()).payments.isEmpty)
    }
    
    @Test func pausedPaymentStaysInTheOpenListAndSurvivesAReload() throws {
        let store = PaymentStore(stack: stack, purchases: Fixture.purchases())
        var netflix = payment("Netflix", minutesAgo: 5)
        try store.save(netflix)
        netflix.togglePause(today: Fixture.day("2026-03-01"))
        try store.save(netflix)
        
        let loaded = try #require(PaymentStore(stack: stack, purchases: Fixture.purchases()).payment(id: netflix.id))
        
        #expect(store.payments.map(\.name) == ["Netflix"])
        #expect(loaded.isArchived)
        #expect(loaded.pauses == [PausePeriod(start: Fixture.day("2026-03-01"))])
        
        var resumed = loaded
        resumed.togglePause(today: Fixture.day("2026-03-20"))
        try store.save(resumed)
        let again = try #require(PaymentStore(stack: stack, purchases: Fixture.purchases()).payment(id: netflix.id))
        
        #expect(!again.isArchived)
        #expect(again.pauses == [PausePeriod(start: Fixture.day("2026-03-01"), end: Fixture.day("2026-03-20"))])
    }
    
    @Test func pausingDoesNotChangeWhichPaymentsAreLocked() throws {
        let store = PaymentStore(stack: stack, purchases: Fixture.purchases())
        var oldest = payment("Oldest", minutesAgo: 30)
        try store.save(oldest)
        try store.save(payment("Middle", minutesAgo: 10))
        try store.save(payment("Newest", minutesAgo: 1))
        oldest.togglePause(today: Fixture.day("2026-03-01"))
        try store.save(oldest)
        
        #expect(store.payments.map(\.name) == ["Oldest", "Middle"])
        #expect(store.lockedPayments.map(\.name) == ["Newest"])
        #expect(store.payment(id: oldest.id)?.isArchived == true)
    }
    
    @Test func everyPaymentFieldSurvivesARealFileAndANewStack() throws {
        let url = try TestPlace.storeURL()
        let first = CoreDataStack(storeURL: url)
        let categoryID = try CategoryStore(stack: first).add(name: "Кино", kind: .subscription)
        
        var full = Fixture.payment(name: "Кинопоиск", amount: Decimal(string: "299.99"), code: "RUB", cycle: .yearly, first: "2026-01-31", last: "2027-01-31")
        full.purpose = "Семья"
        full.categoryID = categoryID
        full.website = "kinopoisk.ru"
        full.icon = .logo("kinopoisk")
        full.colorHex = "#FF6600"
        full.reminder = .threeDays
        full.isArchived = true
        full.pauses = [PausePeriod(start: Fixture.day("2026-02-10"), end: Fixture.day("2026-02-20")), PausePeriod(start: Fixture.day("2026-03-01"))]
        full.pastPrices = [PastPrice(amount: 250, end: Fixture.day("2026-01-20")), PastPrice(amount: nil, end: Fixture.day("2026-02-01"))]
        full.setPaidAmount(Decimal(string: "0.5"), on: Fixture.day("2026-01-31"))
        full.createdAt = Date(timeIntervalSinceReferenceDate: 790_000_000.5)
        
        var byBill = Fixture.payment(name: "Электричество", kind: .expense, amount: nil)
        byBill.createdAt = Date(timeIntervalSinceReferenceDate: 790_000_100)
        
        let store = PaymentStore(stack: first, purchases: Fixture.purchases())
        try store.save(full)
        try store.save(byBill)
        
        let reloaded = PaymentStore(stack: CoreDataStack(storeURL: url), purchases: Fixture.purchases())
        byBill.sortOrder = 1
        full.markedAt = try #require(reloaded.payment(id: full.id)).markedAt
        
        #expect(full.markedAt.keys.sorted() == ["2026-01-31"])
        #expect(reloaded.payments == [full, byBill])
        #expect(reloaded.payment(id: byBill.id)?.amount == nil)
    }
}

@MainActor
struct SpendStoreTests {
    private let stack = memoryStack()
    
    private func spend(_ day: String, amount: Decimal = 100, note: String = "", categoryID: UUID? = nil) -> Spend {
        Spend(amount: amount, currencyCode: "RUB", day: Fixture.day(day), categoryID: categoryID, note: note)
    }
    
    @Test func monthContainsOnlyItsSpendsNewestFirst() throws {
        let store = SpendStore(stack: stack)
        try ["2026-03-01", "2026-04-01", "2026-03-15", "2026-02-28"].map { spend($0) }.forEach { try store.save($0) }
        
        #expect(store.spends(inMonthOf: Fixture.day("2026-03-10")).map(\.day) == Fixture.days("2026-03-15", "2026-03-01"))
        #expect(store.months == Fixture.days("2026-04-01", "2026-03-01", "2026-02-01"))
    }
    
    @Test func cachedMonthRefreshesAfterSaveAndDelete() throws {
        let store = SpendStore(stack: stack)
        let first = spend("2026-03-01")
        try store.save(first)
        #expect(store.spends(inMonthOf: first.day).count == 1)
        
        let revision = store.revision
        let second = spend("2026-03-02")
        try store.save(second)
        #expect(store.spends(inMonthOf: first.day).count == 2)
        #expect(store.revision > revision)
        
        try store.delete(first)
        #expect(store.spends(inMonthOf: first.day).map(\.id) == [second.id])
    }
    
    @Test func lastAddedIsOnlySetForNewSpends() throws {
        let store = SpendStore(stack: stack)
        var spend = spend("2026-03-01", amount: 100)
        try store.save(spend)
        spend.amount = 250
        spend.day = Fixture.day("2026-03-05")
        try store.save(spend)
        
        #expect(store.lastAdded?.amount == 100)
        #expect(store.lastSaved?.day == Fixture.day("2026-03-05"))
        #expect(store.spend(id: spend.id)?.amount == 250)
    }
    
    @Test func searchMatchesNotesIgnoringCaseAndCategories() async throws {
        let categories = CategoryStore(stack: stack)
        let cafe = try categories.add(name: "Кафе", kind: .spending)
        let store = SpendStore(stack: stack)
        try store.save(spend("2026-03-01", note: "Кофе с друзьями"))
        try store.save(spend("2026-03-02", note: "Такси", categoryID: cafe))
        try store.save(spend("2026-03-03", note: "Продукты"))
        
        #expect(try await store.loadSearch("КОФЕ", categoryIDs: []).map(\.note) == ["Кофе с друзьями"])
        #expect(try await Set(store.loadSearch("кофе", categoryIDs: [cafe]).map(\.note)) == ["Кофе с друзьями", "Такси"])
    }
    
    @Test func monthMenuKeepsTheChosenMonthAfterItsLastRecordIsGone() throws {
        let store = SpendStore(stack: stack)
        let october = Fixture.day("2026-10-01")
        let november = Fixture.day("2026-11-01")
        let record = Fixture.record(.spending, 10, on: "2026-10-05")
        try store.save(record)
        try store.delete(record)
        
        #expect(store.months(including: [november, october]) == [november, october])
    }
    
    @Test(arguments: JournalKind.allCases)
    func secondSaveOnTheSameDayStillSignalsTheJournal(kind: JournalKind) throws {
        let store = SpendStore(stack: stack, kind: kind)
        try store.save(Fixture.record(kind, 100, on: "2026-11-27"))
        let first = store.saveCount
        try store.save(Fixture.record(kind, 200, on: "2026-11-27"))
        
        #expect(store.spends(inMonthOf: Fixture.day("2026-11-01")).count == 2)
        #expect(store.saveCount != first)
    }
}

@MainActor
struct AssetStoreTests {
    private let stack = memoryStack()
    
    @Test func assetSurvivesAReloadAndFreeVersionShowsOne() throws {
        let store = AssetStore(stack: stack, purchases: Fixture.purchases())
        var flat = Asset(name: "Квартира", amount: 14_400_000, currencyCode: "RUB", category: .realEstate, note: "Москва")
        flat.createdAt = Date(timeIntervalSinceNow: -600)
        let car = Asset(name: "Машина", amount: 2_300_000, currencyCode: "RUB", category: .vehicles, customIcon: .bicycle)
        try store.save(flat)
        try store.save(car)
        
        let reloaded = AssetStore(stack: stack, purchases: Fixture.purchases())
        
        #expect(reloaded.assets.map(\.name) == ["Квартира"])
        #expect(reloaded.lockedAssets.map(\.name) == ["Машина"])
        #expect(reloaded.assets.first?.note == "Москва")
        #expect(reloaded.lockedAssets.first?.icon == .bicycle)
    }
    
    @Test func editingAnAssetKeepsOneRecordAndItsPlaceAmongLockedOnes() throws {
        let assets = AssetStore(stack: stack, purchases: Fixture.purchases())
        var first = Asset(name: "Квартира", amount: 1_000_000, currencyCode: "RUB", category: .realEstate)
        first.createdAt = Date(timeIntervalSinceNow: -600)
        var second = Asset(name: "Машина", amount: 1_000_000, currencyCode: "RUB", category: .realEstate)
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
}

@MainActor
struct CategoryStoreTests {
    private let stack = memoryStack()
    
    @Test func addedCategoryGoesLastInItsKind() throws {
        let store = CategoryStore(stack: Fixture.seededStack())
        let id = try store.add(name: "Хобби", kind: .spending)
        
        #expect(store.categories(of: .spending).last?.id == id)
        #expect(store.category(id: id)?.customName == "Хобби")
    }
    
    @Test func categoryOfAnotherKindIsIgnored() throws {
        let store = CategoryStore(stack: stack)
        let id = try store.add(name: "Стриминг", kind: .subscription)
        var payment = Fixture.payment(kind: .expense)
        payment.categoryID = id
        
        #expect(store.category(of: payment) == nil)
        
        payment.kind = .subscription
        #expect(store.category(of: payment)?.id == id)
    }
    
    @Test func deleteAndReorder() async throws {
        let store = CategoryStore(stack: stack)
        let a = try store.add(name: "A", kind: .spending)
        let b = try store.add(name: "B", kind: .spending)
        let c = try store.add(name: "C", kind: .spending)
        try store.reorder([c, a, b])
        
        #expect(store.categories(of: .spending).map(\.id) == [c, a, b])
        
        let deleted = try #require(store.category(id: a))
        try await store.delete(deleted)
        #expect(store.categories(of: .spending).map(\.id) == [c, b])
    }
}

@MainActor
struct CategoryColorTests {
    @Test func presetsOfOneKindNeverShareAColor() {
        for kind in CategoryKind.allCases {
            let indexes = DefaultCategory.presets(for: kind).map(\.colorIndex)
            #expect(Set(indexes).count == indexes.count, "\(kind)")
        }
        
        let assets = AssetCategory.allCases.compactMap(\.colorIndex)
        #expect(Set(assets).count == assets.count)
    }
    
    @Test func sameMeaningSharesAColorAcrossKinds() {
        #expect(Set([DefaultCategory.transport.colorIndex, DefaultCategory.rides.colorIndex, AssetCategory.vehicles.colorIndex]).count == 1)
        #expect(Set([DefaultCategory.home.colorIndex, DefaultCategory.housing.colorIndex, AssetCategory.realEstate.colorIndex]).count == 1)
        #expect(DefaultCategory.shopping.colorIndex == DefaultCategory.purchases.colorIndex)
        #expect(DefaultCategory.health.colorIndex == DefaultCategory.wellness.colorIndex)
        #expect(DefaultCategory.food.colorIndex == DefaultCategory.dining.colorIndex)
    }
    
    @Test func customCategoryTakesAFreeSlotOfItsKindAndKeepsIt() throws {
        let stack = Fixture.seededStack()
        let store = CategoryStore(stack: stack)
        
        for kind in CategoryKind.allCases {
            let taken = Set(DefaultCategory.presets(for: kind).map(\.colorIndex))
            let id = try store.add(name: "Своя", kind: kind)
            let color = try #require(store.category(id: id)).colorIndex
            
            #expect(!taken.contains(color), "\(kind)")
            #expect((0..<ShareColor.paletteSize).contains(color))
            #expect(CategoryStore(stack: stack).category(id: id)?.colorIndex == color)
        }
    }
    
    @Test func customIncomeCategoryNeverTakesTheRedSlot() throws {
        let store = CategoryStore(stack: Fixture.seededStack())
        
        for index in 0..<ShareColor.paletteSize {
            let id = try store.add(name: "Аренда \(index)", kind: .income)
            
            #expect(store.category(id: id)?.colorIndex != ShareColor.lossIndex, "\(index)")
        }
    }
    
    @Test func renamedPresetKeepsItsColorAndCustomColorSurvivesAReload() throws {
        let stack = Fixture.seededStack()
        let store = CategoryStore(stack: stack)
        var groceries = try #require(store.category(for: .groceries))
        groceries.customName = "Магазин у дома"
        try store.save(groceries)
        let custom = try store.add(name: "Хобби", kind: .spending)
        let color = try #require(store.category(id: custom)).colorIndex
        let reloaded = CategoryStore(stack: stack)
        
        #expect(reloaded.category(for: .groceries)?.title == "Магазин у дома")
        #expect(reloaded.category(for: .groceries)?.colorIndex == DefaultCategory.groceries.colorIndex)
        #expect(reloaded.category(id: custom)?.colorIndex == color)
        #expect(reloaded.categories(of: .spending).count == DefaultCategory.presets(for: .spending).count + 1)
    }
}
