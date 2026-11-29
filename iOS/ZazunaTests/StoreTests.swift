//
//  StoreTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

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
    
    @Test func savedPaymentSurvivesAReload() throws {
        var payment = Fixture.payment(name: "Ипотека", kind: .expense, amount: Decimal(string: "38500.5"), cycle: .quarterly)
        payment.pauses = [PausePeriod(start: Fixture.day("2026-02-01"), end: Fixture.day("2026-03-01"))]
        payment.pastPrices = [PastPrice(amount: 30000, end: Fixture.day("2026-01-01"))]
        payment.setPaidAmount(39000, on: Fixture.day("2026-01-15"))
        try PaymentStore(stack: stack).save(payment)
        
        let loaded = try #require(PaymentStore(stack: stack).payment(id: payment.id))
        
        #expect(loaded.name == "Ипотека")
        #expect(loaded.kind == .expense)
        #expect(loaded.amount == Decimal(string: "38500.5"))
        #expect(loaded.cycle == .quarterly)
        #expect(loaded.firstBillDate == payment.firstBillDate)
        #expect(loaded.pauses == payment.pauses)
        #expect(loaded.pastPrices == payment.pastPrices)
        #expect(loaded.paidAmounts == payment.paidAmounts)
    }
    
    @Test func editingKeepsOneRecordAndTheFirstLastAdded() throws {
        let store = PaymentStore(stack: stack)
        var payment = Fixture.payment(name: "Netflix")
        try store.save(payment)
        payment.name = "Netflix Premium"
        try store.save(payment)
        
        #expect(store.payments.map(\.name) == ["Netflix Premium"])
        #expect(store.lastAdded?.name == "Netflix")
    }
    
    @Test func freeVersionLocksEverythingAfterTheTwoOldest() throws {
        let store = PaymentStore(stack: stack)
        try store.save(payment("Newest", minutesAgo: 1))
        try store.save(payment("Oldest", minutesAgo: 30))
        try store.save(payment("Middle", minutesAgo: 10))
        
        #expect(store.payments.map(\.name) == ["Oldest", "Middle"])
        #expect(store.lockedPayments.map(\.name) == ["Newest"])
        #expect(store.payment(id: store.lockedPayments[0].id) == nil)
    }
    
    @Test func reorderKeepsLockedPaymentsLast() throws {
        let store = PaymentStore(stack: stack)
        let first = payment("First", minutesAgo: 30)
        let second = payment("Second", minutesAgo: 20)
        let locked = payment("Locked", minutesAgo: 10)
        try [first, second, locked].forEach(store.save)
        
        try store.reorder([second.id, first.id])
        let orders = Dictionary(uniqueKeysWithValues: (store.payments + store.lockedPayments).map { ($0.name, $0.sortOrder) })
        
        #expect(orders == ["Second": 0, "First": 1, "Locked": 2])
    }
    
    @Test func deleteRemovesThePayment() throws {
        let store = PaymentStore(stack: stack)
        let payment = Fixture.payment()
        try store.save(payment)
        try store.delete(payment)
        
        #expect(store.payments.isEmpty)
        #expect(PaymentStore(stack: stack).payments.isEmpty)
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
        try ["2026-03-01", "2026-04-01", "2026-03-15", "2026-02-28"].map { spend($0) }.forEach(store.save)
        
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
    
    @Test func searchMatchesNotesIgnoringCaseAndCategories() throws {
        let categories = CategoryStore(stack: stack)
        let cafe = try categories.add(name: "Кафе", kind: .spending)
        let store = SpendStore(stack: stack)
        try store.save(spend("2026-03-01", note: "Кофе с друзьями"))
        try store.save(spend("2026-03-02", note: "Такси", categoryID: cafe))
        try store.save(spend("2026-03-03", note: "Продукты"))
        
        #expect(store.search("КОФЕ", categoryIDs: []).map(\.note) == ["Кофе с друзьями"])
        #expect(Set(store.search("кофе", categoryIDs: [cafe]).map(\.note)) == ["Кофе с друзьями", "Такси"])
    }
}

@MainActor
struct AssetStoreTests {
    private let stack = memoryStack()
    
    @Test func assetSurvivesAReloadAndFreeVersionShowsOne() throws {
        let store = AssetStore(stack: stack)
        var flat = Asset(name: "Квартира", amount: 14_400_000, currencyCode: "RUB", category: .realEstate, note: "Москва")
        flat.createdAt = Date(timeIntervalSinceNow: -600)
        let car = Asset(name: "Машина", amount: 2_300_000, currencyCode: "RUB", category: .vehicles, customIcon: .bicycle)
        try store.save(flat)
        try store.save(car)
        
        let reloaded = AssetStore(stack: stack)
        
        #expect(reloaded.assets.map(\.name) == ["Квартира"])
        #expect(reloaded.lockedAssets.map(\.name) == ["Машина"])
        #expect(reloaded.assets.first?.note == "Москва")
        #expect(reloaded.lockedAssets.first?.icon == .bicycle)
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
    
    @Test func deleteAndReorder() throws {
        let store = CategoryStore(stack: stack)
        let a = try store.add(name: "A", kind: .spending)
        let b = try store.add(name: "B", kind: .spending)
        let c = try store.add(name: "C", kind: .spending)
        try store.reorder([c, a, b])
        
        #expect(store.categories(of: .spending).map(\.id) == [c, a, b])
        
        let deleted = try #require(store.category(id: a))
        try store.delete(deleted)
        #expect(store.categories(of: .spending).map(\.id) == [c, b])
    }
}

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
    
    @Test func customCategoryTakesAFreeSlotOfItsKindAndKeepsIt() {
        for kind in CategoryKind.allCases {
            let taken = Set(DefaultCategory.presets(for: kind).map(\.colorIndex))
            
            for _ in 0..<20 {
                let category = PaymentCategory(customName: "Своя", kind: kind, sortOrder: 0)
                #expect(!taken.contains(category.colorIndex), "\(kind)")
                #expect((0..<ShareColor.paletteSize).contains(category.colorIndex))
                #expect(category.colorIndex == PaymentCategory(id: category.id, customName: "Другое имя", kind: kind, sortOrder: 5).colorIndex)
            }
        }
    }
}

@MainActor
struct QAPausedPaymentStoreTests {
    private let stack = memoryStack()
    
    private func payment(_ name: String, minutesAgo: Double) -> Payment {
        var payment = Fixture.payment(name: name)
        payment.createdAt = Date(timeIntervalSinceNow: -minutesAgo * 60)
        return payment
    }
    
    @Test func pausedPaymentStaysInTheOpenListAndSurvivesAReload() throws {
        let store = PaymentStore(stack: stack)
        var netflix = payment("Netflix", minutesAgo: 5)
        try store.save(netflix)
        netflix.togglePause(today: Fixture.day("2026-03-01"))
        try store.save(netflix)
        
        let loaded = try #require(PaymentStore(stack: stack).payment(id: netflix.id))
        
        #expect(store.payments.map(\.name) == ["Netflix"])
        #expect(loaded.isArchived)
        #expect(loaded.pauses == [PausePeriod(start: Fixture.day("2026-03-01"))])
        
        var resumed = loaded
        resumed.togglePause(today: Fixture.day("2026-03-20"))
        try store.save(resumed)
        let again = try #require(PaymentStore(stack: stack).payment(id: netflix.id))
        
        #expect(!again.isArchived)
        #expect(again.pauses == [PausePeriod(start: Fixture.day("2026-03-01"), end: Fixture.day("2026-03-20"))])
    }
    
    @Test func pausingDoesNotChangeWhichPaymentsAreLocked() throws {
        let store = PaymentStore(stack: stack)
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
}

@MainActor
struct QAFlowsCategoryColorTests {
    @Test func customIncomeCategoryNeverTakesTheRedSlot() {
        for byte in UInt8(0)..<UInt8(8) {
            let id = UUID(uuid: (0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, byte))
            let category = PaymentCategory(id: id, customName: "Аренда", kind: .income, sortOrder: 0)
            
            #expect(category.colorIndex != 7, "\(byte)")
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

@MainActor
struct StorageQATests {
    private func fileURL() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString).appending(path: "Store.sqlite")
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        return url
    }
    
    @Test func paymentsAreReadAgainAfterATimeZoneChange() throws {
        let stack = memoryStack()
        let store = PaymentStore(stack: stack)
        let payment = Fixture.payment(first: "2026-01-15")
        try store.save(payment)
        let entity = try #require(try stack.first(PaymentEntity.self, id: payment.id))
        entity.firstBillDay = "2026-01-16"
        try stack.save()
        
        NotificationCenter.default.post(name: .NSSystemTimeZoneDidChange, object: nil)
        
        #expect(store.payment(id: payment.id)?.firstBillDate == Fixture.day("2026-01-16"))
    }
    
    @Test func everyPaymentFieldSurvivesARealFileAndANewStack() throws {
        let url = try fileURL()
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
        full.pauses = [PausePeriod(start: Fixture.day("2026-03-01"))]
        full.pastPrices = [PastPrice(amount: nil, end: Fixture.day("2026-02-01"))]
        full.setPaidAmount(Decimal(string: "0.5"), on: Fixture.day("2026-01-31"))
        full.createdAt = Date(timeIntervalSinceReferenceDate: 790_000_000.5)
        
        var byBill = Fixture.payment(name: "Электричество", kind: .expense, amount: nil)
        byBill.createdAt = Date(timeIntervalSinceReferenceDate: 790_000_100)
        
        let store = PaymentStore(stack: first)
        try store.save(full)
        try store.save(byBill)
        
        let reloaded = PaymentStore(stack: CoreDataStack(storeURL: url))
        byBill.sortOrder = 1
        
        #expect(reloaded.payments == [full, byBill])
        #expect(reloaded.payment(id: byBill.id)?.amount == nil)
    }
    
    @Test func journalAndPlansSurviveARealFileAndANewStack() throws {
        let url = try fileURL()
        let first = CoreDataStack(storeURL: url)
        var plan = Fixture.plan(amount: nil, skipped: ["2026-10-05", "2026-11-05"])
        plan.note = "Фриланс"
        try IncomePlanStore(stack: first, incomes: SpendStore(stack: first, kind: .income)).save(plan)
        
        var income = Fixture.record(.income, 1_000, on: "2026-11-06", code: "USD", note: "Заказ", plan: plan, planDay: "2026-11-05", planAmount: nil)
        income.baseCode = "RUB"
        income.baseAmount = 90_000
        try SpendStore(stack: first, kind: .income).save(income)
        let spending = Fixture.record(.spending, Decimal(string: "0.07")!, on: "2026-11-07", code: "EUR")
        try SpendStore(stack: first).save(spending)
        
        let second = CoreDataStack(storeURL: url)
        let incomes = SpendStore(stack: second, kind: .income)
        
        #expect(IncomePlanStore(stack: second, incomes: incomes).plans == [plan])
        #expect(incomes.allSpends() == [income])
        #expect(SpendStore(stack: second).allSpends() == [spending])
    }
}
