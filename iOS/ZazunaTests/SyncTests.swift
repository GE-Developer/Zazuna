//
//  SyncTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import CoreData
import Foundation
import Testing

@MainActor
@Suite(.timeLimit(.minutes(5)))
struct SyncTests {
    private let oldStamp: Int64 = 5_000 << 10
    private let later = Duration.milliseconds(5)
    
    private func device(_ tag: Int64, clock: TestClock? = nil) throws -> CoreDataStack {
        try Fixture.syncDevice(tag, clock: clock)
    }
    
    @discardableResult
    private func sync(_ stack: CoreDataStack, _ transport: any SyncTransport, settings: (any SyncSettings)? = nil, pushOnly: Bool = false) async throws -> Bool {
        try await SyncPass(stack: stack, transport: transport, settings: settings, pushOnly: pushOnly) { true }.run()
    }
    
    private func fetch<Entity: NSManagedObject>(_ type: Entity.Type, _ id: UUID, in stack: CoreDataStack) throws -> Entity? {
        try stack.first(type, id: id)
    }
    
    private func payment(in stack: CoreDataStack, id: UUID = UUID(), name: String = "Netflix") throws -> PaymentEntity {
        let payment = PaymentEntity(context: stack.context)
        payment.id = id
        payment.name = name
        payment.amount = 9.99
        payment.currencyCode = "USD"
        payment.createdAt = Date(timeIntervalSince1970: 1_000)
        try stack.save()
        return payment
    }
    
    private func mark(_ day: String, _ amount: Decimal, of id: UUID, in stack: CoreDataStack) throws {
        let payment = try #require(try fetch(PaymentEntity.self, id, in: stack))
        let chargeID = UUID.charge(payment: id, day: day)
        let charge = try fetch(PaymentChargeEntity.self, chargeID, in: stack) ?? PaymentChargeEntity(context: stack.context)
        charge.id = chargeID
        charge.billDay = day
        charge.amount = amount as NSDecimalNumber
        charge.currencyCode = payment.currencyCode
        charge.createdAt = charge.createdAt ?? .now
        charge.payment = payment
        try stack.save()
    }
    
    private func unmark(_ day: String, of id: UUID, in stack: CoreDataStack) throws {
        let charge = try #require(try fetch(PaymentChargeEntity.self, .charge(payment: id, day: day), in: stack))
        stack.context.delete(charge)
        try stack.save()
    }
    
    private func charges(of id: UUID, in stack: CoreDataStack) throws -> [String: Decimal] {
        let entities = try fetch(PaymentEntity.self, id, in: stack)?.chargeEntities ?? []
        return Dictionary(entities.compactMap { charge in charge.billDay.map { ($0, charge.amount as Decimal? ?? 0) } }) { first, _ in first }
    }
    
    private func balanceRecord(_ amount: Decimal = 50_000, code: String = "RUB", minute: Int = 10 * 60 + 42) -> BalanceRecord {
        let day = Fixture.day("2026-12-14")
        return BalanceRecord(amount: amount, currencyCode: code, day: day, createdAt: day.addingTimeInterval(TimeInterval(minute * 60)))
    }
    
    private func balanceService(on stack: CoreDataStack) throws -> BalanceService {
        BalanceService(store: BalanceStore(stack: stack), payments: PaymentStore(stack: stack, purchases: Fixture.purchases()), spends: SpendStore(stack: stack), incomes: SpendStore(stack: stack, kind: .income), currency: try Usage.currency())
    }
    
    private func balanceKeeper(on stack: CoreDataStack) throws -> BalanceKeeper {
        let store = BalanceStore(stack: stack)
        let payments = PaymentStore(stack: stack, purchases: Fixture.purchases())
        let spends = SpendStore(stack: stack)
        let incomes = SpendStore(stack: stack, kind: .income)
        let service = BalanceService(store: store, payments: payments, spends: spends, incomes: incomes, currency: try Usage.currency())
        return BalanceKeeper(store: store, service: service, payments: payments, spends: spends, incomes: incomes)
    }
    
    private func balanceAmount(on stack: CoreDataStack, today: String = "2026-12-10") async throws -> Decimal? {
        try await balanceService(on: stack).load(today: Fixture.day(today)).summary?.amount
    }
    
    private func syncedNetflix(on server: MemorySyncServer) async throws -> (phone: CoreDataStack, tablet: CoreDataStack, netflix: Payment, start: BalanceRecord) {
        let phone = try device(1)
        let tablet = try device(2)
        let netflix = Fixture.payment(name: "Netflix", amount: 799, first: "2026-01-05")
        let start = BalanceRecord(amount: 50_000, currencyCode: "RUB", day: Fixture.day("2026-12-01"), createdAt: Fixture.moment("2026-12-01", 9))
        try PaymentStore(stack: phone, purchases: Fixture.purchases()).save(netflix)
        try BalanceStore(stack: phone).save(start)
        try await sync(phone, server)
        try await sync(tablet, server)
        return (phone, tablet, netflix, start)
    }
    
    private func object(_ key: SyncKey, in stack: CoreDataStack) throws -> NSManagedObject? {
        let entity = try #require(SyncEntity(rawValue: key.type))
        let request = NSFetchRequest<NSManagedObject>(entityName: entity.entityName)
        request.predicate = NSPredicate(format: "id == %@", key.id as NSUUID)
        return try stack.context.fetch(request).first
    }
    
    private func money(_ amount: String) -> SyncValue {
        .object(["amount": .string(amount), "currencyCode": .string("USD")])
    }
    
    private func change(_ kind: SyncChangeKind, _ entity: SyncEntity, _ id: UUID, at stamp: Int64, _ fields: [String: SyncValue]? = nil) -> SyncChange {
        SyncChange(entity: entity.rawValue, id: id, kind: kind, stamp: stamp, fields: fields, stamps: nil)
    }
    
    private func insert(_ parent: SyncEntity, _ id: UUID, at stamp: Int64) -> SyncChange {
        let fields: [String: SyncValue] = switch parent {
        case .asset: ["name": .string("Flat"), "money": money("1000")]
        case .debt: ["name": .string("Loan"), "money": money("1000")]
        case .goal: ["name": .string("Trip")]
        case .payment: ["name": .string("Netflix"), "kind": .string("subscription"), "money": money("5")]
        default: ["kind": .string("income"), "day": .string("2026-12-01"), "money": money("2000")]
        }
        
        return change(.insert, parent, id, at: stamp, fields)
    }
    
    private func child(of parent: SyncEntity, _ parentID: UUID, at stamp: Int64, goal goalID: UUID = UUID()) -> SyncChange {
        let link = SyncValue.string(parentID.uuidString.lowercased())
        let day = SyncValue.string("2026-12-02")
        
        return switch parent {
        case .asset: change(.insert, .assetEntry, UUID(), at: stamp, ["assetID": link, "day": day, "money": money("10")])
        case .debt: change(.insert, .debtPayment, UUID(), at: stamp, ["debtID": link, "day": day, "money": money("100")])
        case .goal: change(.insert, .goalMove, UUID(), at: stamp, ["goalID": link, "day": day, "money": money("50")])
        case .payment: change(.insert, .paymentCharge, .charge(payment: parentID, day: "2026-12-05"), at: stamp, ["paymentID": link, "billDay": .string("2026-12-05"), "money": money("5")])
        default: change(.insert, .goalMove, .incomePart(income: parentID, goal: goalID), at: stamp, ["incomeID": link, "goalID": .string(goalID.uuidString.lowercased()), "day": day, "money": money("50")])
        }
    }
    
    @Test func presetCategoriesGetTheSameIDsOnEveryDevice() throws {
        let first = try device(1)
        let second = try device(2)
        let ids = { (stack: CoreDataStack) in Set(try stack.fetch(CategoryEntity.self, sortedBy: "sortOrder").compactMap(\.id)) }
        
        #expect(try !ids(first).isEmpty)
        #expect(try ids(first) == ids(second))
    }
    
    @Test func seedingQueuesNothing() throws {
        let stack = try device(1)
        
        #expect(stack.pendingChanges() == 0)
        #expect(!stack.hasRecords(besides: [CategoryEntity.self]))
    }
    
    @Test func savedRecordIsQueuedAndPushed() async throws {
        let server = MemorySyncServer()
        let phone = try device(1)
        let payment = try payment(in: phone)
        
        #expect(phone.pendingChanges() == 1)
        
        try await sync(phone, server)
        
        #expect(phone.pendingChanges() == 0)
        let record = await server.record("payment", payment.id ?? UUID())
        #expect(record?.payload["name"] == .string("Netflix"))
        #expect(record?.payload["money"]?.object?["amount"] == .string("9.99"))
    }
    
    @Test func recordReachesTheSecondDeviceWithItsCategory() async throws {
        let server = MemorySyncServer()
        let phone = try device(1)
        let tablet = try device(2)
        let category = try #require(try phone.fetch(CategoryEntity.self, sortedBy: "sortOrder").first)
        let spend = SpendEntity(context: phone.context)
        spend.id = UUID()
        spend.kind = "spending"
        spend.amount = 12.5
        spend.currencyCode = "EUR"
        spend.day = "2026-12-06"
        spend.createdAt = .now
        spend.category = category
        try phone.save()
        
        try await sync(phone, server)
        try await sync(tablet, server)
        
        let copy = try #require(try fetch(SpendEntity.self, spend.id ?? UUID(), in: tablet))
        #expect(copy.amount == 12.5)
        #expect(copy.category?.id == category.id)
        #expect(tablet.pendingChanges() == 0)
    }
    
    @Test func editsOfDifferentFieldsOnTwoDevicesMerge() async throws {
        let server = MemorySyncServer()
        let clock = TestClock()
        let phone = try device(1, clock: clock)
        let tablet = try device(2, clock: clock)
        let id = try payment(in: phone).id ?? UUID()
        try await sync(phone, server)
        try await sync(tablet, server)
        
        try #require(try fetch(PaymentEntity.self, id, in: phone)).name = "Netflix Premium"
        try phone.save()
        clock.advance(by: later)
        try #require(try fetch(PaymentEntity.self, id, in: tablet)).purpose = "Family"
        try tablet.save()
        
        try await sync(phone, server)
        try await sync(tablet, server)
        try await sync(phone, server)
        
        for stack in [phone, tablet] {
            let payment = try #require(try fetch(PaymentEntity.self, id, in: stack))
            #expect(payment.name == "Netflix Premium")
            #expect(payment.purpose == "Family")
        }
    }
    
    @Test func laterEditOfTheSameFieldWins() async throws {
        let server = MemorySyncServer()
        let clock = TestClock()
        let phone = try device(1, clock: clock)
        let tablet = try device(2, clock: clock)
        let id = try payment(in: phone).id ?? UUID()
        try await sync(phone, server)
        try await sync(tablet, server)
        
        try #require(try fetch(PaymentEntity.self, id, in: phone)).name = "Older"
        try phone.save()
        clock.advance(by: later)
        try #require(try fetch(PaymentEntity.self, id, in: tablet)).name = "Newer"
        try tablet.save()
        
        try await sync(tablet, server)
        try await sync(phone, server)
        try await sync(tablet, server)
        
        #expect(try fetch(PaymentEntity.self, id, in: phone)?.name == "Newer")
        #expect(try fetch(PaymentEntity.self, id, in: tablet)?.name == "Newer")
        #expect(phone.pendingChanges() == 0)
    }
    
    @Test func deleteBeatsAnOfflineEditInBothOrders() async throws {
        for deleteFirst in [true, false] {
            let server = MemorySyncServer()
            let phone = try device(1)
            let tablet = try device(2)
            let id = try payment(in: phone).id ?? UUID()
            try await sync(phone, server)
            try await sync(tablet, server)
            
            phone.context.delete(try #require(try fetch(PaymentEntity.self, id, in: phone)))
            try phone.save()
            try #require(try fetch(PaymentEntity.self, id, in: tablet)).name = "Edited offline"
            try tablet.save()
            
            if deleteFirst {
                try await sync(phone, server)
                try await sync(tablet, server)
            } else {
                try await sync(tablet, server)
                try await sync(phone, server)
                try await sync(tablet, server)
            }
            
            #expect(try fetch(PaymentEntity.self, id, in: phone) == nil)
            #expect(try fetch(PaymentEntity.self, id, in: tablet) == nil)
            #expect(tablet.pendingChanges() == 0)
            #expect(await server.record("payment", id)?.deleted == true)
        }
    }
    
    @Test func cascadeDeleteReachesTheOtherDevice() async throws {
        let server = MemorySyncServer()
        let phone = try device(1)
        let tablet = try device(2)
        let debt = DebtEntity(context: phone.context)
        debt.id = UUID()
        debt.name = "Loan"
        debt.amount = 1000
        debt.currencyCode = "USD"
        debt.createdAt = .now
        let repayment = DebtPaymentEntity(context: phone.context)
        repayment.id = UUID()
        repayment.amount = 100
        repayment.currencyCode = "USD"
        repayment.day = "2026-12-01"
        repayment.createdAt = .now
        repayment.debt = debt
        try phone.save()
        let debtID = try #require(debt.id)
        let repaymentID = try #require(repayment.id)
        try await sync(phone, server)
        try await sync(tablet, server)
        
        #expect(try fetch(DebtPaymentEntity.self, repaymentID, in: tablet)?.debt?.id == debtID)
        
        phone.context.delete(debt)
        try phone.save()
        try await sync(phone, server)
        try await sync(tablet, server)
        
        #expect(try fetch(DebtEntity.self, debtID, in: tablet) == nil)
        #expect(try fetch(DebtPaymentEntity.self, repaymentID, in: tablet) == nil)
        #expect(await server.record("debtPayment", repaymentID)?.deleted == true)
        #expect(await server.record("debt", debtID)?.deleted == true)
    }
    
    @Test func aDebtKeepsItsSideOnEveryDevice() async throws {
        let server = MemorySyncServer()
        let phone = try device(1)
        let tablet = try device(2)
        var loan = Debt(name: "Sam", kind: .lent, category: .personal, amount: 1_000, currencyCode: "USD")
        try DebtStore(stack: phone, purchases: Fixture.purchases()).save(loan)
        try await sync(phone, server)
        try await sync(tablet, server)
        
        #expect(DebtStore(stack: tablet, purchases: Fixture.purchases()).debt(id: loan.id)?.kind == .lent)
        
        loan.kind = .borrowed
        try DebtStore(stack: phone, purchases: Fixture.purchases()).save(loan)
        try await sync(phone, server)
        try await sync(tablet, server)
        
        #expect(DebtStore(stack: tablet, purchases: Fixture.purchases()).debt(id: loan.id)?.kind == .borrowed)
    }
    
    @Test func aSyncedDebtWithoutASideIsBorrowed() async throws {
        let server = MemorySyncServer()
        let phone = try device(1)
        let created = insert(.debt, UUID(), at: oldStamp)
        _ = try await server.inject([created])
        try await sync(phone, server)
        
        #expect(DebtStore(stack: phone, purchases: Fixture.purchases()).debt(id: created.id)?.kind == .borrowed)
        #expect(phone.pendingChanges() == 0)
    }
    
    @Test func childWaitsForItsParentAndIsLinkedWhenItArrives() async throws {
        let server = MemorySyncServer()
        let tablet = try device(2)
        let goalID = UUID()
        let moveID = UUID()
        let stamp: Int64 = 5_000 << 10
        
        _ = try await server.inject([
            SyncChange(entity: "goalMove", id: moveID, kind: .insert, stamp: stamp, fields: [
                "goalID": .string(goalID.uuidString.lowercased()),
                "kind": .string("deposit"),
                "money": .object(["amount": .string("50"), "currencyCode": .string("USD"), "goalAmount": .string("50"), "goalCode": .string("USD")])
            ], stamps: nil)
        ])
        try await sync(tablet, server)
        
        #expect(try fetch(GoalMoveEntity.self, moveID, in: tablet) == nil)
        
        _ = try await server.inject([
            SyncChange(entity: "goal", id: goalID, kind: .insert, stamp: stamp + 1, fields: [
                "name": .string("Trip"),
                "target": .object(["target": .string("1000"), "currencyCode": .string("USD")])
            ], stamps: nil)
        ])
        try await sync(tablet, server)
        
        let move = try #require(try fetch(GoalMoveEntity.self, moveID, in: tablet))
        #expect(move.goal?.id == goalID)
        #expect(move.amount == 50)
        #expect(tablet.pendingChanges() == 0)
    }
    
    @Test func pulledChangesAreNotSentBack() async throws {
        let server = MemorySyncServer()
        let phone = try device(1)
        let tablet = try device(2)
        _ = try payment(in: phone)
        try await sync(phone, server)
        let before = await server.pushes
        
        try await sync(tablet, server)
        
        #expect(tablet.pendingChanges() == 0)
        #expect(await server.pushes == before)
    }
    
    @Test func paidMonthsMarkedOnTwoDevicesAreBothKept() async throws {
        let server = MemorySyncServer()
        let phone = try device(1)
        let tablet = try device(2)
        let id = try payment(in: phone).id ?? UUID()
        try await sync(phone, server)
        try await sync(tablet, server)
        
        try mark("2026-11-05", Decimal(string: "9.99") ?? 0, of: id, in: phone)
        try mark("2026-12-05", Decimal(string: "10.99") ?? 0, of: id, in: tablet)
        
        try await sync(phone, server)
        try await sync(tablet, server)
        try await sync(phone, server)
        
        for stack in [phone, tablet] {
            #expect(try charges(of: id, in: stack) == ["2026-11-05": Decimal(string: "9.99") ?? 0, "2026-12-05": Decimal(string: "10.99") ?? 0])
        }
    }
    
    @Test func sameDayMarkedOnTwoDevicesKeepsOneChargeWithTheLaterAmount() async throws {
        let server = MemorySyncServer()
        let clock = TestClock()
        let phone = try device(1, clock: clock)
        let tablet = try device(2, clock: clock)
        let id = try payment(in: phone).id ?? UUID()
        try await sync(phone, server)
        try await sync(tablet, server)
        
        try mark("2026-11-05", Decimal(string: "9.99") ?? 0, of: id, in: phone)
        clock.advance(by: later)
        try mark("2026-11-05", Decimal(string: "12.49") ?? 0, of: id, in: tablet)
        
        try await sync(phone, server)
        try await sync(tablet, server)
        try await sync(phone, server)
        
        for stack in [phone, tablet] {
            #expect(try charges(of: id, in: stack) == ["2026-11-05": Decimal(string: "12.49") ?? 0])
            #expect(try stack.count(of: PaymentChargeEntity.self) == 1)
        }
    }
    
    @Test func chargeArrivingBeforeItsPaymentWaitsAndThenAttaches() async throws {
        let server = MemorySyncServer()
        let tablet = try device(2)
        let paymentID = UUID()
        let chargeID = UUID.charge(payment: paymentID, day: "2026-11-05")
        let stamp: Int64 = 5_000 << 10
        
        _ = try await server.inject([
            SyncChange(entity: "paymentCharge", id: chargeID, kind: .insert, stamp: stamp, fields: [
                "paymentID": .string(paymentID.uuidString.lowercased()),
                "billDay": .string("2026-11-05"),
                "money": .object(["amount": .string("5"), "currencyCode": .string("USD")])
            ], stamps: nil)
        ])
        try await sync(tablet, server)
        
        #expect(try fetch(PaymentChargeEntity.self, chargeID, in: tablet) == nil)
        #expect(try tablet.parkedCount() == 1)
        
        _ = try await server.inject([
            SyncChange(entity: "payment", id: paymentID, kind: .insert, stamp: stamp + 1, fields: [
                "name": .string("Netflix"),
                "kind": .string("subscription"),
                "firstBillDay": .string("2026-01-05"),
                "money": .object(["amount": .string("5"), "currencyCode": .string("USD")])
            ], stamps: nil)
        ])
        try await sync(tablet, server)
        
        let charge = try #require(try fetch(PaymentChargeEntity.self, chargeID, in: tablet))
        #expect(charge.payment?.id == paymentID)
        #expect(try charges(of: paymentID, in: tablet) == ["2026-11-05": 5])
        #expect(try tablet.parkedCount() == 0)
        #expect(tablet.pendingChanges() == 0)
    }
    
    @Test func skippedDaysMarkedOnTwoDevicesAreBothKeptAndUnskippingTravels() async throws {
        let server = MemorySyncServer()
        let clock = TestClock()
        let phone = try device(1, clock: clock)
        let tablet = try device(2, clock: clock)
        let id = UUID()
        let plan = IncomePlanEntity(context: phone.context)
        plan.id = id
        plan.name = "Salary"
        plan.createdAt = Date(timeIntervalSince1970: 1_000)
        try phone.save()
        try await sync(phone, server)
        try await sync(tablet, server)
        
        try #require(try fetch(IncomePlanEntity.self, id, in: phone)).skippedDays = "2026-11-05"
        try phone.save()
        try #require(try fetch(IncomePlanEntity.self, id, in: tablet)).skippedDays = "2026-12-05"
        try tablet.save()
        try await sync(phone, server)
        try await sync(tablet, server)
        try await sync(phone, server)
        
        for stack in [phone, tablet] {
            #expect(try fetch(IncomePlanEntity.self, id, in: stack)?.skippedDays == "2026-11-05;2026-12-05")
        }
        
        clock.advance(by: later)
        try #require(try fetch(IncomePlanEntity.self, id, in: phone)).skippedDays = "2026-12-05"
        try phone.save()
        try await sync(phone, server)
        try await sync(tablet, server)
        
        #expect(try fetch(IncomePlanEntity.self, id, in: tablet)?.skippedDays == "2026-12-05")
    }
    
    @Test func movedFirstDateAndAMarkFromTheOtherDeviceConverge() async throws {
        let server = MemorySyncServer()
        let phone = try device(1)
        let tablet = try device(2)
        let phoneStore = PaymentStore(stack: phone, purchases: Fixture.purchases())
        let tabletStore = PaymentStore(stack: tablet, purchases: Fixture.purchases())
        let payment = Fixture.payment(name: "Телефон", kind: .expense, amount: 600, first: "2026-01-15")
        try phoneStore.save(payment)
        try phoneStore.setPaidAmount(650, on: Fixture.day("2026-09-15"), of: payment.id)
        try await sync(phone, server)
        try await sync(tablet, server)
        tabletStore.refresh()
        
        var moved = try #require(phoneStore.payment(id: payment.id))
        let initial = moved
        moved.firstBillDate = Fixture.day("2026-01-17")
        try phoneStore.save(PaymentEditor().edited(moved, amount: moved.amount, from: initial))
        try tabletStore.setPaidAmount(700, on: Fixture.day("2026-10-15"), of: payment.id)
        
        let queued = try SyncOutbox(context: phone.context).all().filter { $0.recordType == SyncEntity.paymentCharge.rawValue }
        let deletes = Set(queued.filter { $0.kind == SyncChangeKind.delete.rawValue }.compactMap(\.recordID))
        let inserts = Set(queued.filter { $0.kind == SyncChangeKind.insert.rawValue }.compactMap(\.recordID))
        #expect(deletes == [UUID.charge(payment: payment.id, day: "2026-09-15")])
        #expect(inserts == [UUID.charge(payment: payment.id, day: "2026-09-17")])
        
        try await sync(phone, server)
        try await sync(tablet, server)
        try await sync(phone, server)
        phoneStore.refresh()
        tabletStore.refresh()
        
        for store in [phoneStore, tabletStore] {
            #expect(store.payment(id: payment.id)?.paidAmounts == ["2026-09-17": 650, "2026-10-15": 700])
        }
    }
    
    @Test func aDeletedMarkAndANewOneSurviveALostResponse() async throws {
        let server = MemorySyncServer()
        let clock = TestClock()
        let phone = try device(1, clock: clock)
        let tablet = try device(2, clock: clock)
        let phoneStore = PaymentStore(stack: phone, purchases: Fixture.purchases())
        let payment = Fixture.payment(name: "Gym", amount: 30, first: "2026-01-05")
        try phoneStore.save(payment)
        try phoneStore.setPaidAmount(30, on: Fixture.day("2026-11-05"), of: payment.id)
        try await sync(phone, server)
        
        phone.context.delete(try #require(try phone.first(PaymentChargeEntity.self, id: .charge(payment: payment.id, day: "2026-11-05"))))
        try phone.save()
        await #expect(throws: URLError.self) {
            try await sync(phone, LossyTransport(server: server, drops: 1))
        }
        
        clock.advance(by: later)
        try phoneStore.setPaidAmount(35, on: Fixture.day("2026-11-05"), of: payment.id)
        try await sync(phone, server)
        try await sync(tablet, server)
        
        #expect(PaymentStore(stack: tablet, purchases: Fixture.purchases()).payment(id: payment.id)?.paidAmounts == ["2026-11-05": 35])
        #expect(phone.pendingChanges() == 0)
    }
    
    @Test func markInTheOldCurrencyStaysHiddenAfterACurrencyChangeElsewhere() async throws {
        let server = MemorySyncServer()
        let phone = try device(1)
        let tablet = try device(2)
        let phoneStore = PaymentStore(stack: phone, purchases: Fixture.purchases())
        let tabletStore = PaymentStore(stack: tablet, purchases: Fixture.purchases())
        let payment = Fixture.payment(name: "iCloud", amount: 299, code: "RUB", first: "2026-01-15")
        try phoneStore.save(payment)
        try phoneStore.setPaidAmount(299, on: Fixture.day("2026-10-15"), of: payment.id)
        try await sync(phone, server)
        try await sync(tablet, server)
        tabletStore.refresh()
        
        var changed = try #require(phoneStore.payment(id: payment.id))
        let initial = changed
        changed.currencyCode = "USD"
        try phoneStore.save(PaymentEditor().edited(changed, amount: 3, from: initial))
        try tabletStore.setPaidAmount(299, on: Fixture.day("2026-11-15"), of: payment.id)
        
        try await sync(phone, server)
        try await sync(tablet, server)
        try await sync(phone, server)
        phoneStore.refresh()
        tabletStore.refresh()
        
        for (store, stack) in [(phoneStore, phone), (tabletStore, tablet)] {
            #expect(store.payment(id: payment.id)?.currencyCode == "USD")
            #expect(store.payment(id: payment.id)?.paidAmounts.isEmpty == true)
            #expect(try stack.count(of: PaymentChargeEntity.self) == 1)
        }
    }
    
    @Test func amountAndCurrencyTravelTogether() async throws {
        let server = MemorySyncServer()
        let clock = TestClock()
        let phone = try device(1, clock: clock)
        let tablet = try device(2, clock: clock)
        let id = try payment(in: phone).id ?? UUID()
        try await sync(phone, server)
        try await sync(tablet, server)
        
        try #require(try fetch(PaymentEntity.self, id, in: phone)).currencyCode = "EUR"
        try phone.save()
        clock.advance(by: later)
        try #require(try fetch(PaymentEntity.self, id, in: tablet)).amount = 12
        try tablet.save()
        
        try await sync(phone, server)
        try await sync(tablet, server)
        try await sync(phone, server)
        
        for stack in [phone, tablet] {
            let payment = try #require(try fetch(PaymentEntity.self, id, in: stack))
            #expect(payment.amount == 12)
            #expect(payment.currencyCode == "USD")
        }
    }
    
    @Test func sameReceiptRecordedOnTwoDevicesStaysOne() async throws {
        let server = MemorySyncServer()
        let phone = try device(1)
        let tablet = try device(2)
        let planID = UUID()
        let receiptID = UUID.receipt(plan: planID, day: "2026-12-01")
        
        for stack in [phone, tablet] {
            let income = SpendEntity(context: stack.context)
            income.id = receiptID
            income.kind = "income"
            income.amount = 2000
            income.currencyCode = "USD"
            income.day = "2026-12-01"
            income.planDay = "2026-12-01"
            income.createdAt = .now
            try stack.save()
        }
        
        try await sync(phone, server)
        try await sync(tablet, server)
        try await sync(phone, server)
        
        #expect(await server.records.keys.filter { $0.type == "spend" }.count == 1)
        #expect(try phone.count(of: SpendEntity.self) == 1)
        #expect(try tablet.count(of: SpendEntity.self) == 1)
    }
    
    @Test func receiptRecordedOfflineForADeletedPlanBecomesOneOffEverywhere() async throws {
        let server = MemorySyncServer()
        let phone = try device(1)
        let tablet = try device(2)
        let planID = UUID()
        let plan = IncomePlanEntity(context: phone.context)
        plan.id = planID
        plan.name = "Salary"
        plan.createdAt = Date(timeIntervalSince1970: 1_000)
        try phone.save()
        try await sync(phone, server)
        try await sync(tablet, server)
        
        let receiptID = UUID.receipt(plan: planID, day: "2026-12-01")
        let income = SpendEntity(context: tablet.context)
        income.id = receiptID
        income.kind = "income"
        income.amount = 2000
        income.currencyCode = "USD"
        income.day = "2026-12-01"
        income.planDay = "2026-12-01"
        income.planAmount = 2000
        income.plan = try fetch(IncomePlanEntity.self, planID, in: tablet)
        income.createdAt = .now
        try tablet.save()
        
        phone.context.delete(try #require(try fetch(IncomePlanEntity.self, planID, in: phone)))
        try phone.save()
        try await sync(phone, server)
        try await sync(tablet, server)
        try await sync(phone, server)
        
        let stored = try #require(await server.record("spend", receiptID))
        #expect(stored.payload["planned"]?.object?["plan"] == .null)
        #expect(try fetch(IncomePlanEntity.self, planID, in: tablet) == nil)
        
        for stack in [phone, tablet] {
            let receipt = try #require(try fetch(SpendEntity.self, receiptID, in: stack))
            #expect(receipt.plan == nil)
            #expect(receipt.planDay == nil)
            #expect(receipt.amount == 2000)
        }
        
        #expect(tablet.pendingChanges() == 0)
        #expect(tablet.failedChanges() == 0)
    }
    
    @Test func renamedPresetUploadsAsAFullRecord() async throws {
        let server = MemorySyncServer()
        let phone = try device(1)
        let tablet = try device(2)
        let preset = try #require(try phone.fetch(CategoryEntity.self, sortedBy: "sortOrder").first)
        preset.customName = "Streaming"
        try phone.save()
        
        try await sync(phone, server)
        
        let id = try #require(preset.id).uuidString.lowercased()
        let stored = await server.settings.categories[id]?.object
        #expect(stored?["customName"] == .string("Streaming"))
        #expect(stored?["kind"] != nil)
        #expect(await server.record("category", preset.id ?? UUID()) == nil)
        #expect(phone.pendingChanges() == 0)
        
        try await sync(tablet, server)
        #expect(try fetch(CategoryEntity.self, preset.id ?? UUID(), in: tablet)?.customName == "Streaming")
        #expect(try tablet.count(of: CategoryEntity.self) == phone.count(of: CategoryEntity.self))
    }
    
    @Test func deletingACategoryAlsoSendsTheClearedLink() async throws {
        let server = MemorySyncServer()
        let phone = try device(1)
        let tablet = try device(2)
        let category = try #require(try phone.fetch(CategoryEntity.self, sortedBy: "sortOrder").first)
        let categoryID = try #require(category.id)
        let id = try payment(in: phone).id ?? UUID()
        try #require(try fetch(PaymentEntity.self, id, in: phone)).category = category
        try phone.save()
        try await sync(phone, server)
        
        phone.context.delete(category)
        try phone.save()
        
        let rows = try SyncOutbox(context: phone.context).all()
        #expect(rows.count == 2)
        #expect(rows.contains { $0.recordID == categoryID && $0.kind == "delete" })
        #expect(rows.contains { $0.recordID == id && SyncOutbox.stamps(of: $0).keys.contains("categoryID") })
        
        try await sync(phone, server)
        try await sync(tablet, server)
        
        #expect(try fetch(PaymentEntity.self, id, in: tablet)?.category == nil)
        #expect(try tablet.parkedCount() == 0)
    }
    
    @Test func removedPaidMonthDisappearsOnTheOtherDevice() async throws {
        let server = MemorySyncServer()
        let phone = try device(1)
        let tablet = try device(2)
        let id = try payment(in: phone).id ?? UUID()
        try mark("2026-11-05", Decimal(string: "9.99") ?? 0, of: id, in: phone)
        try await sync(phone, server)
        try await sync(tablet, server)
        #expect(try charges(of: id, in: tablet) == ["2026-11-05": Decimal(string: "9.99") ?? 0])
        
        try unmark("2026-11-05", of: id, in: phone)
        try await sync(phone, server)
        try await sync(tablet, server)
        
        #expect(try charges(of: id, in: tablet).isEmpty)
        #expect(await server.record("paymentCharge", .charge(payment: id, day: "2026-11-05"))?.deleted == true)
    }
    
    @Test func pullWaitsWhileAFormIsOpen() async throws {
        let server = MemorySyncServer()
        let phone = try device(1)
        let tablet = try device(2)
        let id = try payment(in: phone).id ?? UUID()
        try await sync(phone, server)
        
        let blocked = try await SyncPass(stack: tablet, transport: server, settings: nil, canApply: { false }) { true }.run()
        
        #expect(!blocked)
        #expect(try fetch(PaymentEntity.self, id, in: tablet) == nil)
        #expect(try SyncOutbox(context: tablet.context).state().cursor == 0)
        
        try await sync(tablet, server)
        #expect(try fetch(PaymentEntity.self, id, in: tablet) != nil)
    }
    
    @Test func localChangesArePushedBeforePulling() async throws {
        let server = MemorySyncServer()
        let phone = try device(1)
        try await sync(phone, server)
        let before = await server.calls.count
        _ = try payment(in: phone)
        
        try await sync(phone, server)
        
        #expect(await server.calls.dropFirst(before).first == "push")
    }
    
    @Test func unknownEpochIsLearnedBeforeTheFirstPush() async throws {
        let server = MemorySyncServer()
        let phone = try device(1)
        _ = try payment(in: phone)
        
        try await sync(phone, server)
        
        #expect(await server.calls.prefix(2) == ["pull", "push"])
        #expect(try SyncOutbox(context: phone.context).state().epoch == 0)
        #expect(phone.pendingChanges() == 0)
    }
    
    @Test func pushOnlyPassDoesNotPull() async throws {
        let server = MemorySyncServer()
        let phone = try device(1)
        try await sync(phone, server)
        let before = await server.calls.count
        _ = try payment(in: phone)
        
        try await sync(phone, server, pushOnly: true)
        
        #expect(Array(await server.calls.dropFirst(before)) == ["push"])
        #expect(phone.pendingChanges() == 0)
    }
    
    @Test func failedChangesAreRetriedOnTheNextStart() async throws {
        let server = MemorySyncServer()
        let phone = try device(1)
        let spotify = UUID()
        _ = try payment(in: phone)
        try await sync(phone, server)
        let cursor = try SyncOutbox(context: phone.context).state().cursor
        _ = try payment(in: phone, id: spotify, name: "Spotify")
        try #require(try SyncOutbox(context: phone.context).all().first).isFailed = true
        try phone.save(mode: .untracked)
        try phone.prepareSync()
        
        #expect(cursor > 0)
        #expect(phone.failedChanges() == 0)
        #expect(try SyncOutbox(context: phone.context).state().cursor == cursor)
        
        try await sync(phone, server)
        
        #expect(await server.record("payment", spotify) != nil)
        #expect(phone.pendingChanges() == 0)
    }
    
    @Test func currencySettingsReachTheOtherDevice() async throws {
        let server = MemorySyncServer()
        let phone = try device(1)
        let tablet = try device(2)
        let phoneSettings = FakeSettings()
        let tabletSettings = FakeSettings()
        phoneSettings.base = "GEL"
        try phone.recordSettingsChange([SyncSettingsField.baseCurrency])
        
        try await sync(phone, server, settings: phoneSettings)
        try await sync(tablet, server, settings: tabletSettings)
        
        #expect(tabletSettings.base == "GEL")
        #expect(phone.pendingChanges() == 0)
    }
    
    @Test func theLaterOfTwoCurrencyEditsWins() async throws {
        let server = MemorySyncServer()
        let phone = try device(1)
        let tablet = try device(2)
        let phoneSettings = FakeSettings()
        let tabletSettings = FakeSettings()
        try await sync(phone, server, settings: phoneSettings)
        try await sync(tablet, server, settings: tabletSettings)
        
        phoneSettings.base = "GEL"
        try phone.recordSettingsChange([SyncSettingsField.baseCurrency])
        try await sync(phone, server, settings: phoneSettings)
        tabletSettings.base = "EUR"
        try tablet.recordSettingsChange([SyncSettingsField.baseCurrency])
        try await sync(tablet, server, settings: tabletSettings)
        try await sync(phone, server, settings: phoneSettings)
        
        #expect(await server.settings.base == "EUR")
        #expect(phoneSettings.base == "EUR")
        #expect(tabletSettings.base == "EUR")
    }
    
    @Test func pendingSettingSurvivesAPullAndIsSentAfterwards() async throws {
        let server = MemorySyncServer()
        let phone = try device(1)
        let phoneSettings = FakeSettings()
        await server.touchSettings { $0.base = "EUR"; $0.data["theme"] = .string("dark") }
        
        phoneSettings.base = "GEL"
        try phone.recordSettingsChange([SyncSettingsField.baseCurrency])
        try await sync(phone, server, settings: phoneSettings)
        
        #expect(phoneSettings.base == "GEL")
        #expect(phoneSettings.theme == "dark")
        #expect(await server.settings.base == "GEL")
        #expect(phone.pendingChanges() == 0)
    }
    
    @Test func defaultNameNeverReplacesANameAlreadyInTheAccount() async throws {
        let server = MemorySyncServer()
        let phone = try device(1)
        let phoneSettings = FakeSettings()
        await server.touchSettings { $0.name = "Mike" }
        
        phoneSettings.name = "Apple Name"
        try phone.recordSettingsChange([SyncSettingsField.nameDefault])
        try await sync(phone, server, settings: phoneSettings)
        
        #expect(await server.settings.name == "Mike")
        #expect(phoneSettings.name == "Mike")
        
        phoneSettings.name = "Michael"
        try phone.recordSettingsChange([SyncSettingsField.name])
        try await sync(phone, server, settings: phoneSettings)
        
        #expect(await server.settings.name == "Michael")
    }
    
    @Test func categoryRenameAndReorderFromTwoDevicesMerge() async throws {
        let server = MemorySyncServer()
        let phone = try device(1)
        let tablet = try device(2)
        let id = try #require(try phone.fetch(CategoryEntity.self, sortedBy: "sortOrder").first?.id)
        try await sync(phone, server)
        try await sync(tablet, server)
        
        try #require(try fetch(CategoryEntity.self, id, in: phone)).customName = "Streaming"
        try phone.save()
        try #require(try fetch(CategoryEntity.self, id, in: tablet)).sortOrder = 9
        try tablet.save()
        try await sync(phone, server)
        try await sync(tablet, server)
        try await sync(phone, server)
        
        for stack in [phone, tablet] {
            let category = try #require(try fetch(CategoryEntity.self, id, in: stack))
            #expect(category.customName == "Streaming")
            #expect(category.sortOrder == 9)
        }
    }
    
    @Test func refusedCategoryStaysQueuedAsFailed() async throws {
        let server = MemorySyncServer()
        let phone = try device(1)
        let id = try #require(try phone.fetch(CategoryEntity.self, sortedBy: "sortOrder").first?.id)
        try await sync(phone, server)
        await server.limitCategories(to: 10)
        
        try #require(try fetch(CategoryEntity.self, id, in: phone)).customName = "Streaming"
        try phone.save()
        try await sync(phone, server)
        
        #expect(phone.failedChanges() == 1)
        #expect(await server.settings.categories[id.uuidString.lowercased()]?.object?["customName"] == nil)
        
        await server.limitCategories(to: 262_144)
        try phone.prepareSync()
        try await sync(phone, server)
        
        #expect(phone.failedChanges() == 0)
        #expect(await server.settings.categories[id.uuidString.lowercased()]?.object?["customName"] == .string("Streaming"))
    }
    
    @Test func deletedCategoryStaysDeletedAndLeavesNoParkedChildren() async throws {
        let server = MemorySyncServer()
        let phone = try device(1)
        let tablet = try device(2)
        let category = try #require(try phone.fetch(CategoryEntity.self, sortedBy: "sortOrder").first)
        let categoryID = try #require(category.id)
        try await sync(phone, server)
        try await sync(tablet, server)
        
        phone.context.delete(category)
        try phone.save()
        try #require(try fetch(CategoryEntity.self, categoryID, in: tablet)).customName = "Late edit"
        let spend = SpendEntity(context: tablet.context)
        spend.id = UUID()
        spend.kind = "spending"
        spend.amount = 5
        spend.currencyCode = "USD"
        spend.day = "2026-12-01"
        spend.createdAt = .now
        spend.category = try fetch(CategoryEntity.self, categoryID, in: tablet)
        try tablet.save()
        
        try await sync(phone, server)
        try await sync(tablet, server)
        try await sync(phone, server)
        
        #expect(await server.settings.categories[categoryID.uuidString.lowercased()] == .object(["deleted": .bool(true)]))
        for stack in [phone, tablet] {
            #expect(try fetch(CategoryEntity.self, categoryID, in: stack) == nil)
        }
        
        let fresh = try device(3)
        #expect(try fetch(CategoryEntity.self, categoryID, in: fresh) != nil)
        try await sync(fresh, server)
        
        #expect(try fetch(CategoryEntity.self, categoryID, in: fresh) == nil)
        #expect(try fresh.count(of: SpendEntity.self) == 1)
        #expect(try fresh.parkedCount() == 0)
    }
    
    @Test func wipeElsewhereResetsThisDeviceAndKeepsItsPendingSettings() async throws {
        let server = MemorySyncServer()
        let phone = try device(1)
        let tablet = try device(2)
        let tabletSettings = FakeSettings()
        _ = try payment(in: phone)
        try await sync(phone, server)
        try await sync(tablet, server, settings: tabletSettings)
        
        _ = try payment(in: tablet, name: "Offline")
        tabletSettings.base = "GEL"
        try tablet.recordSettingsChange([SyncSettingsField.baseCurrency])
        let epoch = try await server.wipe()
        
        await #expect(throws: SyncReset(epoch: epoch)) {
            try await sync(tablet, server, settings: tabletSettings)
        }
        
        try tablet.resetData(epoch: epoch)
        
        #expect(try tablet.count(of: PaymentEntity.self) == 0)
        #expect(try tablet.count(of: CategoryEntity.self) > 0)
        #expect(tablet.pendingChanges() == 1)
        
        try await sync(tablet, server, settings: tabletSettings)
        
        #expect(await server.records.isEmpty)
        #expect(await server.settings.base == "GEL")
        #expect(try SyncOutbox(context: tablet.context).state().epoch == epoch)
        #expect(tablet.pendingChanges() == 0)
    }
    
    @Test func pushWithAnOldEpochIsRefused() async throws {
        let server = MemorySyncServer()
        let phone = try device(1)
        try await sync(phone, server)
        _ = try await server.wipe()
        _ = try payment(in: phone)
        
        await #expect(throws: SyncReset.self) {
            try await sync(phone, server)
        }
        
        #expect(await server.records.isEmpty)
    }
    
    @Test func eraseDropsTheQueueAndTheCursor() async throws {
        let server = MemorySyncServer()
        let phone = try device(1)
        _ = try payment(in: phone)
        try await sync(phone, server)
        _ = try payment(in: phone, name: "Spotify")
        
        phone.erase()
        
        #expect(phone.pendingChanges() == 0)
        #expect(try SyncOutbox(context: phone.context).state().cursor == 0)
    }
    
    @Test func freshDeviceRestoresEverything() async throws {
        let server = MemorySyncServer()
        let phone = try device(1)
        for index in 0..<30 {
            _ = try payment(in: phone, name: "Payment \(index)")
        }
        try await sync(phone, server)
        
        let fresh = try device(3)
        try await sync(fresh, server)
        
        #expect(try fresh.count(of: PaymentEntity.self) == 30)
        #expect(fresh.pendingChanges() == 0)
    }
    
    @Test func lostResponseThenEditDoesNotUndoAnotherDevicesDelete() async throws {
        let server = MemorySyncServer()
        let clock = TestClock()
        let phone = try device(1, clock: clock)
        let tablet = try device(2, clock: clock)
        let id = try payment(in: phone).id ?? UUID()
        let lossy = LossyTransport(server: server, drops: 1)
        
        await #expect(throws: URLError.self) {
            try await sync(phone, lossy)
        }
        #expect(phone.pendingChanges() == 1)
        
        try await sync(tablet, server)
        tablet.context.delete(try #require(try fetch(PaymentEntity.self, id, in: tablet)))
        try tablet.save()
        try await sync(tablet, server)
        
        clock.advance(by: later)
        try #require(try fetch(PaymentEntity.self, id, in: phone)).name = "Edited after the lost response"
        try phone.save()
        try await sync(phone, server)
        
        #expect(await server.record("payment", id)?.deleted == true)
        #expect(try fetch(PaymentEntity.self, id, in: phone) == nil)
        #expect(phone.pendingChanges() == 0)
    }
    
    @Test func lostResponseThenUnmarkedMonthStaysUnmarked() async throws {
        let server = MemorySyncServer()
        let clock = TestClock()
        let phone = try device(1, clock: clock)
        let id = UUID()
        let payment = PaymentEntity(context: phone.context)
        payment.id = id
        payment.name = "Gym"
        payment.amount = 30
        payment.currencyCode = "USD"
        payment.createdAt = .now
        try phone.save()
        try mark("2026-11-05", 30, of: id, in: phone)
        let chargeID = UUID.charge(payment: id, day: "2026-11-05")
        
        await #expect(throws: URLError.self) {
            try await sync(phone, LossyTransport(server: server, drops: 1))
        }
        #expect(await server.record("paymentCharge", chargeID)?.payload["money"]?.object?["amount"] == .string("30"))
        
        clock.advance(by: later)
        try unmark("2026-11-05", of: id, in: phone)
        try await sync(phone, server)
        
        #expect(await server.record("paymentCharge", chargeID)?.deleted == true)
        #expect(phone.pendingChanges() == 0)
    }
    
    @Test func editDuringAPushIsSentAfterwards() async throws {
        let server = MemorySyncServer()
        let phone = try device(1)
        let id = try payment(in: phone).id ?? UUID()
        let transport = HookTransport(server: server) {
            let payment = try? phone.first(PaymentEntity.self, id: id)
            payment?.name = "Renamed while sending"
            try? phone.save()
        }
        
        try await sync(phone, transport)
        try await sync(phone, server)
        
        #expect(await server.record("payment", id)?.payload["name"] == .string("Renamed while sending"))
        #expect(phone.pendingChanges() == 0)
    }
    
    @Test func deleteThenRecreateDuringAPushKeepsTheRecord() async throws {
        let server = MemorySyncServer()
        let phone = try device(1)
        let id = UUID.receipt(plan: UUID(), day: "2026-12-01")
        let make = {
            let income = SpendEntity(context: phone.context)
            income.id = id
            income.kind = "income"
            income.amount = 2000
            income.currencyCode = "USD"
            income.day = "2026-12-01"
            income.createdAt = .now
            try? phone.save()
        }
        make()
        try await sync(phone, server)
        
        phone.context.delete(try #require(try fetch(SpendEntity.self, id, in: phone)))
        try phone.save()
        let transport = HookTransport(server: server) { make() }
        
        try await sync(phone, transport)
        try await sync(phone, server)
        
        #expect(await server.record("spend", id)?.deleted == false)
        #expect(try fetch(SpendEntity.self, id, in: phone) != nil)
        #expect(phone.pendingChanges() == 0)
    }
    
    @Test func childOnAnEarlierPageWaitsForItsParent() async throws {
        let server = MemorySyncServer()
        let phone = try device(1)
        let goal = GoalEntity(context: phone.context)
        goal.id = UUID()
        goal.name = "Trip"
        goal.target = 1000
        goal.currencyCode = "USD"
        goal.createdAt = .now
        let move = GoalMoveEntity(context: phone.context)
        move.id = UUID()
        move.kind = "deposit"
        move.amount = 50
        move.currencyCode = "USD"
        move.day = "2026-12-01"
        move.createdAt = .now
        move.goal = goal
        try phone.save()
        let goalID = try #require(goal.id)
        let moveID = try #require(move.id)
        try await sync(phone, server)
        
        for index in 0..<520 {
            let filler = PaymentEntity(context: phone.context)
            filler.id = UUID()
            filler.name = "Filler \(index)"
            filler.currencyCode = "USD"
            filler.createdAt = .now
        }
        try phone.save()
        try await sync(phone, server)
        goal.name = "Trip to Japan"
        try phone.save()
        try await sync(phone, server)
        
        let fresh = try device(3)
        try await sync(fresh, server)
        
        #expect(try fetch(GoalMoveEntity.self, moveID, in: fresh)?.goal?.id == goalID)
        #expect(try fetch(GoalEntity.self, goalID, in: fresh)?.name == "Trip to Japan")
        #expect(try fresh.count(of: PaymentEntity.self) == 520)
        #expect(try fresh.parkedCount() == 0)
    }
    
    @Test func orphanFromADeviceThatOnlyPushedIsNotKeptParked() async throws {
        let server = MemorySyncServer()
        let phone = try device(1)
        let tablet = try device(2)
        let loan = Debt(name: "Loan", amount: 1_000, currencyCode: "USD")
        let repayment = DebtPayment(debtID: loan.id, amount: 100, currencyCode: "USD")
        try DebtStore(stack: phone, purchases: Fixture.purchases()).save(loan)
        try await sync(phone, server)
        try await sync(tablet, server)
        
        try DebtStore(stack: phone, purchases: Fixture.purchases()).delete(loan)
        try await sync(phone, server)
        try DebtStore(stack: tablet, purchases: Fixture.purchases()).save(repayment)
        try await sync(tablet, server, pushOnly: true)
        try await sync(phone, server)
        
        #expect(try fetch(DebtPaymentEntity.self, repayment.id, in: phone) == nil)
        #expect(try phone.parkedCount() == 0)
        #expect(await server.record("debtPayment", repayment.id)?.deleted == false)
        
        let fresh = try device(3)
        try await sync(fresh, PagedTransport(server: server))
        
        #expect(try fresh.count(of: DebtPaymentEntity.self) == 0)
        #expect(try fresh.parkedCount() == 0)
    }
    
    @Test(arguments: [SyncEntity.asset, .debt, .goal, .payment, .spend])
    func childArrivingAfterItsParentWasDeletedHereIsDropped(parent: SyncEntity) async throws {
        let server = MemorySyncServer()
        let phone = try device(1)
        let goalID = UUID()
        let created = insert(parent, UUID(), at: oldStamp)
        let orphan = child(of: parent, created.id, at: oldStamp + 10, goal: goalID)
        _ = try await server.inject([created, insert(.goal, goalID, at: oldStamp)])
        try await sync(phone, server)
        
        phone.context.delete(try #require(try object(created.key, in: phone)))
        try phone.save()
        try await sync(phone, server)
        _ = try await server.inject([orphan])
        try await sync(phone, server)
        try await sync(phone, server)
        
        #expect(try object(orphan.key, in: phone) == nil)
        #expect(try phone.parkedCount() == 0)
        #expect(phone.pendingChanges() == 0)
    }
    
    @Test func childOfAParentRecreatedLaterInTheSamePullIsKept() async throws {
        let server = MemorySyncServer()
        let phone = try device(1)
        let created = insert(.payment, UUID(), at: oldStamp)
        _ = try await server.inject([created])
        try await sync(phone, server)
        
        phone.context.delete(try #require(try fetch(PaymentEntity.self, created.id, in: phone)))
        try phone.save()
        try await sync(phone, server)
        let deleted = try #require(await server.record("payment", created.id)?.deletedStamp)
        let charge = child(of: .payment, created.id, at: deleted + 11)
        _ = try await server.inject([
            insert(.payment, created.id, at: deleted + 10),
            charge,
            change(.patch, .payment, created.id, at: deleted + 12, ["name": .string("Netflix 4K")])
        ])
        try await sync(phone, PagedTransport(server: server))
        
        #expect(try fetch(PaymentChargeEntity.self, charge.id, in: phone)?.payment?.id == created.id)
        #expect(try fetch(PaymentEntity.self, created.id, in: phone)?.name == "Netflix 4K")
        #expect(try phone.parkedCount() == 0)
    }
    
    @Test func receiptKeepsItsRecreatedPlanWhenThePlanComesOnALaterPage() async throws {
        let server = MemorySyncServer()
        let phone = try device(1)
        let planID = UUID()
        let receiptID = UUID.receipt(plan: planID, day: "2026-12-01")
        let salary: [String: SyncValue] = ["name": .string("Salary"), "money": money("2000")]
        _ = try await server.inject([change(.insert, .incomePlan, planID, at: oldStamp, salary)])
        try await sync(phone, server)
        
        phone.context.delete(try #require(try fetch(IncomePlanEntity.self, planID, in: phone)))
        try phone.save()
        try await sync(phone, server)
        let deleted = try #require(await server.record("incomePlan", planID)?.deletedStamp)
        _ = try await server.inject([
            change(.insert, .incomePlan, planID, at: deleted + 10, salary),
            change(.insert, .spend, receiptID, at: deleted + 11, [
                "kind": .string("income"),
                "day": .string("2026-12-01"),
                "money": money("2000"),
                "planned": .object(["plan": .string(planID.uuidString.lowercased()), "planDay": .string("2026-12-01"), "planAmount": .string("2000")])
            ]),
            change(.patch, .incomePlan, planID, at: deleted + 12, ["name": .string("Salary 2")])
        ])
        try await sync(phone, PagedTransport(server: server))
        
        #expect(try fetch(SpendEntity.self, receiptID, in: phone)?.plan?.id == planID)
        #expect(try fetch(IncomePlanEntity.self, planID, in: phone)?.name == "Salary 2")
        #expect(try phone.parkedCount() == 0)
    }
    
    @Test func parkedChildIsDroppedWhenItsParentsTombstoneComesOnALaterPage() async throws {
        let server = MemorySyncServer()
        let created = insert(.payment, UUID(), at: oldStamp)
        let charge = child(of: .payment, created.id, at: oldStamp + 1)
        _ = try await server.inject([created, charge, change(.delete, .payment, created.id, at: oldStamp + 2)])
        let fresh = try device(3)
        
        try await sync(fresh, PagedTransport(server: server))
        
        #expect(try fetch(PaymentChargeEntity.self, charge.id, in: fresh) == nil)
        #expect(try fresh.parkedCount() == 0)
    }
    
    @Test func parkedChildWaitsWhenAFormOpensBeforeThePullEnds() async throws {
        let server = MemorySyncServer()
        let tablet = try device(2)
        let paymentID = UUID()
        let charge = child(of: .payment, paymentID, at: oldStamp)
        _ = try await server.inject([charge])
        try await sync(tablet, server)
        _ = try await server.inject([insert(.payment, paymentID, at: oldStamp + 1)])
        var isEditing = false
        
        _ = try await SyncPass(stack: tablet, transport: server, settings: nil, canApply: { !isEditing }, didReceive: { _ in isEditing = true }) { true }.run()
        
        #expect(try fetch(PaymentEntity.self, paymentID, in: tablet) != nil)
        #expect(try fetch(PaymentChargeEntity.self, charge.id, in: tablet) == nil)
        #expect(try tablet.parkedCount() == 1)
        
        try await sync(tablet, server)
        
        #expect(try fetch(PaymentChargeEntity.self, charge.id, in: tablet)?.payment?.id == paymentID)
        #expect(try tablet.parkedCount() == 0)
    }
    
    @Test func freshDeviceLearnsDeletedCategoriesFromTheServer() async throws {
        let server = MemorySyncServer()
        let phone = try device(1)
        let tablet = try device(2)
        let groceries = UUID.preset(.groceries, kind: .spending)
        let spend = Fixture.record(.spending, 5, on: "2026-12-01", code: "USD", categoryID: groceries)
        try await sync(phone, server)
        try await sync(tablet, server)
        try SpendStore(stack: tablet).save(spend)
        try await sync(tablet, server)
        
        phone.context.delete(try #require(try fetch(CategoryEntity.self, groceries, in: phone)))
        try phone.save()
        try await sync(phone, server)
        
        #expect(try phone.count(of: SpendEntity.self) == 1)
        #expect(try fetch(SpendEntity.self, spend.id, in: phone)?.category == nil)
        #expect(try phone.count(of: SyncTombstoneEntity.self) == 1)
        
        let fresh = try device(3)
        #expect(try fetch(CategoryEntity.self, groceries, in: fresh) != nil)
        try await sync(fresh, server)
        
        #expect(try fresh.count(of: SpendEntity.self) == 1)
        #expect(try fetch(SpendEntity.self, spend.id, in: fresh)?.category == nil)
        #expect(try fetch(CategoryEntity.self, groceries, in: fresh) == nil)
        #expect(try fresh.count(of: SyncTombstoneEntity.self) == 1)
        #expect(try fresh.parkedCount() == 0)
    }
    
    @Test func pulledPagesRedrawTheScreensOnce() async throws {
        let server = MemorySyncServer()
        let phone = try device(1)
        let stamp: Int64 = 5_000 << 10
        let changes = (0..<1_001).map { index in
            SyncChange(entity: "payment", id: UUID(), kind: .insert, stamp: stamp + Int64(index), fields: [
                "name": .string("Service \(index)"),
                "kind": .string("subscription")
            ], stamps: nil)
        }
        _ = try await server.inject(changes)
        var redraws = 0
        
        _ = try await SyncPass(stack: phone, transport: server, settings: nil, didApply: { redraws += 1 }) { true }.run()
        
        #expect(try phone.count(of: PaymentEntity.self) == 1_001)
        #expect(redraws == 1)
    }
    
    @Test func largeQueueIsSentInBatchesOfTwoHundred() async throws {
        let server = MemorySyncServer()
        let phone = try device(1)
        try await sync(phone, server)
        
        for index in 0..<450 {
            _ = try payment(in: phone, name: "Service \(index)")
        }
        let before = await server.pushes
        try await sync(phone, server)
        
        #expect(await server.pushes - before == 3)
        #expect(await server.records.filter { $0.key.type == "payment" && !$0.value.deleted }.count == 450)
        #expect(phone.pendingChanges() == 0)
    }
    
    @Test func stampsAreUniqueAndGrow() {
        let now = Date(timeIntervalSince1970: 1_000)
        let phone = SyncClock(tag: 1, now: { now })
        let tablet = SyncClock(tag: 2, now: { now })
        let seen = SyncClock(tag: 1, now: { now.addingTimeInterval(60) }).next(after: 0)
        
        let fromPhone = phone.next(after: seen)
        let fromTablet = tablet.next(after: seen)
        
        #expect(fromPhone > seen)
        #expect(fromTablet > seen)
        #expect(fromPhone != fromTablet)
    }
    
    @Test func balanceRecordReachesTheSecondDeviceWithItsMomentAndNegativeAmount() async throws {
        let server = MemorySyncServer()
        let phone = try device(1)
        let tablet = try device(2)
        let record = balanceRecord(try #require(Decimal(string: "-1250.5")), code: "GEL")
        try BalanceStore(stack: phone).save(record)
        
        try await sync(phone, server)
        try await sync(tablet, server)
        
        let stored = try #require(await server.record("balance", record.id))
        #expect(stored.payload["money"]?.object?["amount"] == .string("-1250.5"))
        #expect(stored.payload["money"]?.object?["currencyCode"] == .string("GEL"))
        #expect(stored.payload["day"] == .string("2026-12-14"))
        #expect(stored.payload["createdAt"] == .int(Int64(record.createdAt.timeIntervalSince1970 * 1_000)))
        #expect(BalanceStore(stack: tablet).records == [record])
        #expect(tablet.pendingChanges() == 0)
    }
    
    @Test func editedBalanceAmountTravelsWithItsCurrency() async throws {
        let server = MemorySyncServer()
        let clock = TestClock()
        let phone = try device(1, clock: clock)
        let tablet = try device(2, clock: clock)
        let record = balanceRecord(50_000, code: "RUB")
        try BalanceStore(stack: phone).save(record)
        try await sync(phone, server)
        try await sync(tablet, server)
        
        var inDollars = record
        inDollars.currencyCode = "USD"
        try BalanceStore(stack: phone).save(inDollars)
        clock.advance(by: later)
        var corrected = record
        corrected.amount = 48_000
        try BalanceStore(stack: tablet).save(corrected)
        
        try await sync(phone, server)
        try await sync(tablet, server)
        try await sync(phone, server)
        
        for stack in [phone, tablet] {
            let copy = try #require(BalanceStore(stack: stack).record(id: record.id))
            #expect(copy.amount == 48_000)
            #expect(copy.currencyCode == "RUB")
            #expect(copy.day == record.day)
            #expect(copy.createdAt == record.createdAt)
        }
    }
    
    @Test func deletedBalanceRecordDisappearsOnTheOtherDevice() async throws {
        let server = MemorySyncServer()
        let phone = try device(1)
        let tablet = try device(2)
        let store = BalanceStore(stack: phone)
        let start = balanceRecord(50_000, minute: 9 * 60)
        let adjustment = balanceRecord(48_000, minute: 18 * 60)
        try store.save(start)
        try store.save(adjustment)
        try await sync(phone, server)
        try await sync(tablet, server)
        
        #expect(BalanceStore(stack: tablet).records == [start, adjustment])
        
        try store.delete(adjustment)
        try await sync(phone, server)
        try await sync(tablet, server)
        
        #expect(BalanceStore(stack: tablet).records == [start])
        #expect(BalanceStore(stack: tablet).records.last == start)
        #expect(await server.record("balance", adjustment.id)?.deleted == true)
        #expect(tablet.pendingChanges() == 0)
    }
    
    @Test func wipeRemovesBalanceRecordsEverywhere() async throws {
        let server = MemorySyncServer()
        let phone = try device(1)
        let tablet = try device(2)
        try BalanceStore(stack: phone).save(balanceRecord())
        try await sync(phone, server)
        try await sync(tablet, server)
        
        #expect(try tablet.count(of: BalanceEntity.self) == 1)
        
        let epoch = try await server.wipe()
        
        for stack in [phone, tablet] {
            await #expect(throws: SyncReset(epoch: epoch)) {
                try await sync(stack, server)
            }
            
            try stack.resetData(epoch: epoch)
            
            #expect(try stack.count(of: BalanceEntity.self) == 0)
            #expect(!stack.hasRecords(besides: [CategoryEntity.self]))
            #expect(stack.pendingChanges() == 0)
        }
        
        #expect(await server.records.isEmpty)
    }
    
    @Test func balanceSwitchReachesTheOtherDevice() async throws {
        let server = MemorySyncServer()
        let phone = try device(1)
        let tablet = try device(2)
        let phoneBalance = BalanceSettings(defaults: TestPlace.defaults())
        let tabletBalance = BalanceSettings(defaults: TestPlace.defaults())
        
        phoneBalance.choose(true)
        try phone.recordSettingsChange([SyncSettingsField.balance])
        try await sync(phone, server, settings: phoneBalance)
        try await sync(tablet, server, settings: tabletBalance)
        
        #expect(await server.settings.data["isBalanceOn"] == .bool(true))
        #expect(tabletBalance.choice == .on)
        
        tabletBalance.choose(false)
        try tablet.recordSettingsChange([SyncSettingsField.balance])
        try await sync(tablet, server, settings: tabletBalance)
        try await sync(phone, server, settings: phoneBalance)
        
        #expect(await server.settings.data["isBalanceOn"] == .bool(false))
        #expect(phoneBalance.choice == .off)
        #expect(phone.pendingChanges() == 0)
        #expect(tablet.pendingChanges() == 0)
    }
    
    @Test func skippedQuestionIsKnownToTheSecondDeviceAfterItsFirstPull() async throws {
        let server = MemorySyncServer()
        let phone = try device(1)
        let tablet = try device(2)
        let phoneBalance = BalanceSettings(defaults: TestPlace.defaults())
        let tabletBalance = BalanceSettings(defaults: TestPlace.defaults())
        
        phoneBalance.choose(false)
        try phone.recordSettingsChange([SyncSettingsField.balance])
        try await sync(phone, server, settings: phoneBalance)
        
        #expect(tabletBalance.choice == .unanswered)
        
        try await sync(tablet, server, settings: tabletBalance)
        let hasServerSettings = try SyncOutbox(context: tablet.context).state().settingsAt != nil
        tabletBalance.ask(isNewAccount: true, hasServerSettings: hasServerSettings, hasRecords: tablet.hasRecords(besides: [CategoryEntity.self]))
        
        #expect(hasServerSettings)
        #expect(tabletBalance.choice == .off)
        #expect(!tabletBalance.isAsking)
        #expect(tablet.pendingChanges() == 0)
    }
    
    @Test func refusedRecordWaitsAsFailedUntilTheNextStart() async throws {
        let server = MemorySyncServer()
        let phone = try device(1)
        let record = balanceRecord()
        await server.refuse("balance")
        try BalanceStore(stack: phone).save(record)
        
        try await sync(phone, server)
        
        #expect(phone.failedChanges() == 1)
        #expect(phone.pendingChanges() == 1)
        #expect(await server.record("balance", record.id) == nil)
        
        await server.allow("balance")
        try phone.prepareSync()
        try await sync(phone, server)
        
        #expect(phone.failedChanges() == 0)
        #expect(phone.pendingChanges() == 0)
        #expect(await server.record("balance", record.id)?.payload["day"] == .string("2026-12-14"))
    }
    
    @Test func deletionShiftsReachTheOtherDeviceWithThePaymentTombstone() async throws {
        let server = MemorySyncServer()
        let (phone, tablet, netflix, start) = try await syncedNetflix(on: server)
        
        #expect(try await balanceAmount(on: tablet) == Decimal(49_201))
        
        try balanceKeeper(on: phone).delete(netflix, now: Fixture.moment("2026-12-10", 12))
        try await sync(phone, server)
        try await sync(tablet, server)
        
        let shift = try #require(await server.record("balance", .shift(of: netflix.id, after: start.id)))
        let first = try #require(await server.record("balance", start.id))
        
        #expect(PaymentStore(stack: tablet, purchases: Fixture.purchases()).payments.isEmpty)
        #expect(BalanceStore(stack: tablet).records == [start])
        #expect(BalanceStore(stack: tablet).shifts.count == 1)
        #expect(BalanceStore(stack: tablet).shifts == BalanceStore(stack: phone).shifts)
        #expect(try await balanceAmount(on: tablet) == Decimal(49_201))
        #expect(shift.payload["deletedItem"] == .string(netflix.id.uuidString.lowercased()))
        #expect(first.payload["deletedItem"] == nil)
        #expect(phone.pendingChanges() == 0)
        #expect(tablet.pendingChanges() == 0)
    }
    
    @Test func sameDeletionOnTwoDevicesKeepsOneShiftPerSegment() async throws {
        let server = MemorySyncServer()
        let (phone, tablet, netflix, start) = try await syncedNetflix(on: server)
        
        try balanceKeeper(on: phone).delete(netflix, now: Fixture.moment("2026-12-10", 12))
        try balanceKeeper(on: tablet).delete(netflix, now: Fixture.moment("2026-12-10", 13))
        try await sync(phone, server)
        try await sync(tablet, server)
        try await sync(phone, server)
        
        for stack in [phone, tablet] {
            #expect(BalanceStore(stack: stack).shifts.map { $0.record.id } == [UUID.shift(of: netflix.id, after: start.id)])
            #expect(try await balanceAmount(on: stack) == Decimal(49_201))
            #expect(stack.pendingChanges() == 0)
        }
        
        #expect(await server.records.keys.filter { $0.type == "balance" }.count == 2)
    }
    
    @Test func planDeletionKeepsTheSumOnTheOtherDevice() async throws {
        let server = MemorySyncServer()
        let phone = try device(1)
        let tablet = try device(2)
        let phoneIncomes = SpendStore(stack: phone, kind: .income)
        let salary = Fixture.plan("Зарплата", amount: 90_000, first: "2026-09-05")
        var receipt = Fixture.record(.income, 90_000, on: "2026-11-08", plan: salary, planDay: "2026-11-05", planAmount: 90_000)
        receipt.createdAt = Fixture.moment("2026-11-08", 10)
        try IncomePlanStore(stack: phone, incomes: phoneIncomes).save(salary)
        try BalanceStore(stack: phone).save(BalanceRecord(amount: 50_000, currencyCode: "RUB", day: Fixture.day("2026-11-07"), createdAt: Fixture.moment("2026-11-07", 9)))
        try phoneIncomes.save(receipt)
        try await sync(phone, server)
        try await sync(tablet, server)
        
        #expect(try await balanceAmount(on: tablet, today: "2026-11-20") == Decimal(50_000))
        
        try IncomePlanStore(stack: phone, incomes: phoneIncomes).delete(salary)
        try await sync(phone, server)
        try await sync(tablet, server)
        
        let kept = try #require(SpendStore(stack: tablet, kind: .income).spend(id: receipt.id))
        let stored = try #require(await server.record("spend", receipt.id))
        
        #expect(IncomePlanStore(stack: tablet, incomes: SpendStore(stack: tablet, kind: .income)).plans.isEmpty)
        #expect(kept.planID == nil)
        #expect(kept.planDay == nil)
        #expect(kept.keptPlanDay == "2026-11-05")
        #expect(try await balanceAmount(on: tablet, today: "2026-11-20") == Decimal(50_000))
        #expect(try tablet.count(of: BalanceEntity.self) == 1)
        #expect(stored.payload["keptPlanDay"] == .string("2026-11-05"))
        #expect(stored.payload["planned"]?.object?["plan"] == .null)
    }
    
    @Test func remoteTombstoneMakesNoShift() async throws {
        let server = MemorySyncServer()
        let (phone, tablet, netflix, _) = try await syncedNetflix(on: server)
        
        try PaymentStore(stack: phone, purchases: Fixture.purchases()).delete(netflix)
        try await sync(phone, server)
        try await sync(tablet, server)
        
        #expect(PaymentStore(stack: tablet, purchases: Fixture.purchases()).payments.isEmpty)
        #expect(try tablet.count(of: BalanceEntity.self) == 1)
        #expect(BalanceStore(stack: tablet).shifts.isEmpty)
        #expect(try await balanceAmount(on: tablet) == Decimal(50_000))
        #expect(try await balanceAmount(on: phone) == Decimal(50_000))
    }
    
    @Test func shiftArrivingBeforeItsPaymentTombstoneChangesNothing() async throws {
        let server = MemorySyncServer()
        let (phone, tablet, netflix, _) = try await syncedNetflix(on: server)
        var calls = 0
        
        #expect(try await balanceAmount(on: tablet) == Decimal(49_201))
        
        try balanceKeeper(on: phone).delete(netflix, now: Fixture.moment("2026-12-10", 12))
        try await sync(phone, server)
        _ = try await SyncPass(stack: tablet, transport: PagedTransport(server: server), settings: nil, canApply: {
            calls += 1
            return calls <= 2
        }) { true }.run()
        
        #expect(BalanceStore(stack: tablet).shifts.count == 1)
        #expect(PaymentStore(stack: tablet, purchases: Fixture.purchases()).payments.map { $0.id } == [netflix.id])
        #expect(try await balanceAmount(on: tablet) == Decimal(49_201))
        
        try await sync(tablet, server)
        
        #expect(PaymentStore(stack: tablet, purchases: Fixture.purchases()).payments.isEmpty)
        #expect(try await balanceAmount(on: tablet) == Decimal(49_201))
    }
    
    @Test func secondDeletionOfAPaymentThatCameBackReachesTheOtherDevice() async throws {
        let server = MemorySyncServer()
        let (phone, tablet, netflix, start) = try await syncedNetflix(on: server)
        
        try balanceKeeper(on: phone).delete(netflix, now: Fixture.moment("2026-12-10", 12))
        try await sync(phone, server)
        try PaymentStore(stack: phone, purchases: Fixture.purchases()).save(netflix)
        try await sync(phone, server)
        try await sync(tablet, server)
        
        #expect(PaymentStore(stack: tablet, purchases: Fixture.purchases()).payments.map { $0.id } == [netflix.id])
        #expect(try await balanceAmount(on: tablet, today: "2027-01-06") == Decimal(48_402))
        
        try balanceKeeper(on: phone).delete(netflix, now: Fixture.moment("2027-01-06", 12))
        try await sync(phone, server)
        try await sync(tablet, server)
        
        for stack in [phone, tablet] {
            #expect(PaymentStore(stack: stack, purchases: Fixture.purchases()).payments.isEmpty)
            #expect(BalanceStore(stack: stack).shifts.map { $0.record.id } == [UUID.shift(of: netflix.id, after: start.id)])
            #expect(BalanceStore(stack: stack).shifts.map { $0.record.amount } == [Decimal(-1_598)])
            #expect(try await balanceAmount(on: stack, today: "2027-01-06") == Decimal(48_402))
            #expect(stack.pendingChanges() == 0)
        }
    }
    
    @Test func memoryServerKnowsEverySyncedEntity() async {
        let synced = Set(SyncEntity.allCases.filter { $0 != .category }.map(\.rawValue))
        
        #expect(await MemorySyncServer().knownEntities == synced)
    }
}
