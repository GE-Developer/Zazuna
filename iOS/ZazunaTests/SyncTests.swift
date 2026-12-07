//
//  SyncTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import CoreData
import Foundation
import Testing

actor MemorySyncServer: SyncTransport {
    struct Record {
        var payload: [String: SyncValue] = [:]
        var stamps: [String: Int64] = [:]
        var deleted = false
        var deletedStamp: Int64?
        var born: Int64 = 0
        var seq: Int64 = 0
    }
    
    struct Settings {
        var name: String?
        var email: String? = "user@test.invalid"
        var categories: [String: SyncValue] = [:]
        var base: String?
        var entry: String?
        var data: [String: SyncValue] = [:]
        var epoch: Int64 = 0
        var version = 0
    }
    
    private(set) var records: [SyncKey: Record] = [:]
    private(set) var settings = Settings()
    private(set) var pushes = 0
    private(set) var calls: [String] = []
    private var seq: Int64 = 0
    private var categoryLimit = 262_144
    private var requiresUpdate = false
    private let entities: Set<String> = ["payment", "paymentCharge", "spend", "incomePlan", "goal", "goalMove", "asset", "assetEntry", "debt", "debtPayment"]
    private let deletedMark: SyncValue = .object(["deleted": .bool(true)])
    
    func record(_ type: String, _ id: UUID) -> Record? {
        records[SyncKey(type: type, id: id)]
    }
    
    func pull(after cursor: Int64, epoch: Int64?, settingsAt: String?, limit: Int) async throws -> SyncPage {
        calls.append("pull")
        guard !requiresUpdate else { throw SyncUpdateRequired() }
        
        if let epoch, epoch != settings.epoch {
            return SyncPage(epoch: settings.epoch, reset: true, rows: [], more: false, settings: nil)
        }
        
        let candidates = records.filter { $0.value.seq > cursor }.sorted { $0.value.seq < $1.value.seq }
        let rows = candidates.prefix(limit).map { key, record in
            SyncRow(entity: key.type, id: key.id, payload: record.payload, stamps: record.stamps, deleted: record.deleted, deletedStamp: record.deletedStamp, seq: record.seq)
        }
        
        return SyncPage(
            epoch: settings.epoch,
            reset: false,
            rows: rows,
            more: candidates.count > limit,
            settings: settingsAt == stamp ? nil : settingsRow
        )
    }
    
    func push(_ changes: [SyncChange], settings payload: [String: SyncValue]?, epoch: Int64, settingsAt: String?) async throws -> SyncPushResponse {
        pushes += 1
        calls.append("push")
        guard !requiresUpdate else { throw SyncUpdateRequired() }
        
        guard epoch == settings.epoch else {
            return SyncPushResponse(epoch: settings.epoch, reset: true, results: [], settings: nil, rejected: [])
        }
        
        let rejected = payload.map(merge) ?? []
        let results = changes.enumerated().map { index, change in apply(change, index: index + 1) }
        let returnsSettings = payload != nil || settingsAt != stamp
        return SyncPushResponse(epoch: settings.epoch, reset: false, results: results, settings: returnsSettings ? settingsRow : nil, rejected: rejected)
    }
    
    func wipe() async throws -> Int64 {
        calls.append("wipe")
        guard !requiresUpdate else { throw SyncUpdateRequired() }
        records = [:]
        settings.categories = [:]
        settings.epoch += 1
        settings.version += 1
        return settings.epoch
    }
    
    func inject(_ changes: [SyncChange]) async throws -> SyncPushResponse {
        try await push(changes, settings: nil, epoch: settings.epoch, settingsAt: nil)
    }
    
    func touchSettings(_ change: @Sendable (inout Settings) -> Void) {
        change(&settings)
        settings.version += 1
    }
    
    func limitCategories(to bytes: Int) {
        categoryLimit = bytes
    }
    
    func requireUpdate(_ value: Bool) {
        requiresUpdate = value
    }
    
    private var stamp: String {
        "v\(settings.version)"
    }
    
    private var settingsRow: SyncSettingsRow {
        SyncSettingsRow(
            name: settings.name,
            email: settings.email,
            categories: settings.categories,
            baseCurrency: settings.base,
            entryCurrency: settings.entry,
            data: settings.data,
            epoch: settings.epoch,
            updatedAt: stamp
        )
    }
    
    private func merge(_ payload: [String: SyncValue]) -> [String] {
        let before = settingsRow
        var rejected: [String] = []
        let pattern = /^[A-Z0-9]{2,10}$/
        
        if let value = payload[SyncSettingsField.name] {
            switch value {
            case .null: settings.name = nil
            case .string(let text): settings.name = trimmed(text)
            default: rejected.append(SyncSettingsField.name)
            }
        }
        
        if let value = payload[SyncSettingsField.nameDefault] {
            switch value {
            case .null: break
            case .string(let text): if settings.name == nil { settings.name = trimmed(text) }
            default: rejected.append(SyncSettingsField.nameDefault)
            }
        }
        
        if let value = payload[SyncSettingsField.baseCurrency] {
            if let code = value.string, code.wholeMatch(of: pattern) != nil {
                settings.base = code
            } else {
                rejected.append(SyncSettingsField.baseCurrency)
            }
        }
        
        if let value = payload[SyncSettingsField.entryCurrency] {
            if value == .null {
                settings.entry = nil
            } else if let code = value.string, code.wholeMatch(of: pattern) != nil {
                settings.entry = code
            } else {
                rejected.append(SyncSettingsField.entryCurrency)
            }
        }
        
        if let value = payload[SyncSettingsField.data] {
            if let object = value.object {
                for (key, item) in object {
                    switch (key, item) {
                    case ("terms_accepted_at", .string):
                        if settings.data[key] == nil { settings.data[key] = item }
                    case ("terms_accepted_at", _):
                        break
                    case (_, .null):
                        settings.data[key] = nil
                    case (_, .string), (_, .int), (_, .double), (_, .bool):
                        settings.data[key] = item
                    default:
                        rejected.append(SyncSettingsField.dataPrefix + key)
                    }
                }
            } else {
                rejected.append(SyncSettingsField.data)
            }
        }
        
        if let value = payload[SyncSettingsField.categories] {
            let previous = settings.categories
            
            for (key, item) in value.object ?? [:] {
                let id = key.lowercased()
                guard UUID(uuidString: id) != nil, let fields = item.object else {
                    rejected.append(SyncSettingsField.categories + "." + key)
                    continue
                }
                
                if settings.categories[id] == deletedMark {
                    continue
                } else if item == deletedMark {
                    settings.categories[id] = deletedMark
                } else {
                    var merged = settings.categories[id]?.object ?? [:]
                    for (field, fieldValue) in fields where field != "deleted" {
                        merged[field] = fieldValue == .null ? nil : fieldValue
                    }
                    settings.categories[id] = .object(merged)
                }
            }
            
            if value.object == nil || ((try? JSONEncoder().encode(settings.categories).count) ?? 0) > categoryLimit {
                settings.categories = previous
                rejected.append(SyncSettingsField.categories)
            }
        }
        
        if settingsRow != before {
            settings.version += 1
        }
        
        return rejected
    }
    
    private func trimmed(_ text: String) -> String? {
        let value = String(text.trimmingCharacters(in: .whitespaces).unicodeScalars.prefix(50).map(Character.init))
        return value.isEmpty ? nil : value
    }
    
    private func apply(_ change: SyncChange, index: Int) -> SyncResult {
        guard entities.contains(change.entity) else {
            return SyncResult(index: index, status: .invalid, seq: nil, payload: nil, stamps: nil, deleted: nil)
        }
        
        let key = change.key
        let existing = records[key]
        let status: SyncResultStatus
        
        switch change.kind {
        case .delete:
            if let existing, existing.deleted || change.stamp <= existing.born {
                status = .stale
            } else {
                var record = existing ?? Record()
                record.deleted = true
                record.deletedStamp = change.stamp
                record.payload = [:]
                record.stamps = [:]
                record.seq = next()
                records[key] = record
                status = .applied
                
                if change.entity == "incomePlan" {
                    detachReceipts(of: change.id, stamp: change.stamp)
                }
            }
        case .patch where existing == nil:
            status = .missing
        case _ where existing?.deleted == true && (change.kind == .patch || change.stamp <= (existing?.deletedStamp ?? 0)):
            status = .deleted
        default:
            let isLive = existing.map { !$0.deleted } ?? false
            var record = isLive ? existing ?? Record() : Record()
            var taken = 0
            let fields = change.fields ?? [:]
            
            for (field, value) in fields {
                let stamp = change.stamps?[field] ?? change.stamp
                guard stamp > (record.stamps[field] ?? 0) else { continue }
                record.payload[field] = value == .null ? nil : value
                record.stamps[field] = stamp
                taken += 1
            }
            
            let isCreation = change.kind == .insert && !isLive
            if taken == 0, !isCreation {
                status = .stale
            } else {
                let isDetached = change.entity == "spend" && detachFromDeletedPlan(&record)
                record.deleted = false
                record.deletedStamp = nil
                record.born = max(existing?.born ?? 0, change.kind == .insert ? change.stamp : 0)
                record.seq = next()
                records[key] = record
                status = taken == fields.count && !isDetached ? .applied : .partial
            }
        }
        
        let current = records[key]
        let returnsRow = status != .applied && status != .missing && status != .invalid
        return SyncResult(
            index: index,
            status: status,
            seq: current?.seq,
            payload: returnsRow ? current?.payload : nil,
            stamps: returnsRow ? current?.stamps : nil,
            deleted: current?.deleted
        )
    }
    
    private func detachFromDeletedPlan(_ record: inout Record) -> Bool {
        guard
            let text = record.payload["planned"]?.object?["plan"]?.string,
            let plan = UUID(uuidString: text),
            let planRecord = records[SyncKey(type: "incomePlan", id: plan)],
            planRecord.deleted
        else { return false }
        
        record.payload["planned"] = .object(["plan": .null, "planDay": .null, "planAmount": .null])
        record.stamps["planned"] = max(record.stamps["planned"] ?? 0, planRecord.deletedStamp ?? 0, 1)
        return true
    }
    
    private func detachReceipts(of plan: UUID, stamp: Int64) {
        let planID = plan.uuidString.lowercased()
        
        for (key, record) in records where key.type == "spend" && !record.deleted {
            guard record.payload["planned"]?.object?["plan"]?.string == planID else { continue }
            var detached = record
            detached.payload["planned"] = .object(["plan": .null, "planDay": .null, "planAmount": .null])
            detached.stamps["planned"] = max(stamp, record.stamps["planned"] ?? 0)
            detached.seq = next()
            records[key] = detached
        }
    }
    
    private func next() -> Int64 {
        seq += 1
        return seq
    }
}

actor LossyTransport: SyncTransport {
    let server: MemorySyncServer
    var dropsLeft: Int
    
    init(server: MemorySyncServer, drops: Int) {
        self.server = server
        dropsLeft = drops
    }
    
    func pull(after cursor: Int64, epoch: Int64?, settingsAt: String?, limit: Int) async throws -> SyncPage {
        try await server.pull(after: cursor, epoch: epoch, settingsAt: settingsAt, limit: limit)
    }
    
    func push(_ changes: [SyncChange], settings: [String: SyncValue]?, epoch: Int64, settingsAt: String?) async throws -> SyncPushResponse {
        let response = try await server.push(changes, settings: settings, epoch: epoch, settingsAt: settingsAt)
        guard dropsLeft > 0 else { return response }
        dropsLeft -= 1
        throw URLError(.timedOut)
    }
    
    func wipe() async throws -> Int64 {
        let epoch = try await server.wipe()
        guard dropsLeft > 0 else { return epoch }
        dropsLeft -= 1
        throw URLError(.timedOut)
    }
}

actor HookTransport: SyncTransport {
    let server: MemorySyncServer
    let hook: @MainActor @Sendable () -> Void
    private var isDone = false
    
    init(server: MemorySyncServer, hook: @escaping @MainActor @Sendable () -> Void) {
        self.server = server
        self.hook = hook
    }
    
    func pull(after cursor: Int64, epoch: Int64?, settingsAt: String?, limit: Int) async throws -> SyncPage {
        try await server.pull(after: cursor, epoch: epoch, settingsAt: settingsAt, limit: limit)
    }
    
    func push(_ changes: [SyncChange], settings: [String: SyncValue]?, epoch: Int64, settingsAt: String?) async throws -> SyncPushResponse {
        let response = try await server.push(changes, settings: settings, epoch: epoch, settingsAt: settingsAt)
        if !isDone {
            isDone = true
            await hook()
        }
        return response
    }
    
    func wipe() async throws -> Int64 {
        try await server.wipe()
    }
}

@MainActor
final class FakeSettings: SyncSettings {
    var base = "USD"
    var entry: String?
    var name: String?
    var theme = "system"
    
    var syncFields: [String: SyncValue] {
        [
            SyncSettingsField.baseCurrency: .string(base),
            SyncSettingsField.entryCurrency: entry.map(SyncValue.string) ?? .null,
            SyncSettingsField.name: name.map(SyncValue.string) ?? .null,
            SyncSettingsField.nameDefault: name.map(SyncValue.string) ?? .null,
            "data.theme": .string(theme)
        ]
    }
    
    func applySync(_ fields: [String: SyncValue]) {
        if let code = fields[SyncSettingsField.baseCurrency]?.string { base = code }
        if let value = fields[SyncSettingsField.entryCurrency] { entry = value.string }
        if let value = fields[SyncSettingsField.name] { name = value.string }
        if let value = fields["data.theme"]?.string { theme = value }
    }
}

@MainActor
struct SyncTests {
    private func device(_ tag: Int64) throws -> CoreDataStack {
        try Fixture.syncDevice(tag)
    }
    
    @discardableResult
    private func sync(_ stack: CoreDataStack, _ server: MemorySyncServer, settings: (any SyncSettings)? = nil) async throws -> Bool {
        try await SyncPass(stack: stack, transport: server, settings: settings) { true }.run()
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
    
    private func pause() async throws {
        try await Task.sleep(for: .milliseconds(5))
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
        let phone = try device(1)
        let tablet = try device(2)
        let id = try payment(in: phone).id ?? UUID()
        try await sync(phone, server)
        try await sync(tablet, server)
        
        try #require(try fetch(PaymentEntity.self, id, in: phone)).name = "Netflix Premium"
        try phone.save()
        try await pause()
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
        let phone = try device(1)
        let tablet = try device(2)
        let id = try payment(in: phone).id ?? UUID()
        try await sync(phone, server)
        try await sync(tablet, server)
        
        try #require(try fetch(PaymentEntity.self, id, in: phone)).name = "Older"
        try phone.save()
        try await pause()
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
        let phone = try device(1)
        let tablet = try device(2)
        let id = try payment(in: phone).id ?? UUID()
        try await sync(phone, server)
        try await sync(tablet, server)
        
        try mark("2026-11-05", Decimal(string: "9.99") ?? 0, of: id, in: phone)
        try await pause()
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
        #expect(try SyncOutbox(context: tablet.context).parked().count == 1)
        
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
        #expect(try SyncOutbox(context: tablet.context).parked().isEmpty)
        #expect(tablet.pendingChanges() == 0)
    }
    
    @Test func skippedDaysMarkedOnTwoDevicesAreBothKeptAndUnskippingTravels() async throws {
        let server = MemorySyncServer()
        let phone = try device(1)
        let tablet = try device(2)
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
        
        try await pause()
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
        let phoneStore = PaymentStore(stack: phone)
        let tabletStore = PaymentStore(stack: tablet)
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
    
    @Test func unmarkAndMarkAgainSurviveALostResponse() async throws {
        let server = MemorySyncServer()
        let phone = try device(1)
        let tablet = try device(2)
        let phoneStore = PaymentStore(stack: phone)
        let payment = Fixture.payment(name: "Gym", amount: 30, first: "2026-01-05")
        try phoneStore.save(payment)
        try phoneStore.setPaidAmount(30, on: Fixture.day("2026-11-05"), of: payment.id)
        try await sync(phone, server)
        
        try phoneStore.setPaidAmount(nil, on: Fixture.day("2026-11-05"), of: payment.id)
        await #expect(throws: URLError.self) {
            try await SyncPass(stack: phone, transport: LossyTransport(server: server, drops: 1), settings: nil) { true }.run()
        }
        
        try await pause()
        try phoneStore.setPaidAmount(35, on: Fixture.day("2026-11-05"), of: payment.id)
        try await sync(phone, server)
        try await sync(tablet, server)
        
        #expect(PaymentStore(stack: tablet).payment(id: payment.id)?.paidAmounts == ["2026-11-05": 35])
        #expect(phone.pendingChanges() == 0)
    }
    
    @Test func markInTheOldCurrencyStaysHiddenAfterACurrencyChangeElsewhere() async throws {
        let server = MemorySyncServer()
        let phone = try device(1)
        let tablet = try device(2)
        let phoneStore = PaymentStore(stack: phone)
        let tabletStore = PaymentStore(stack: tablet)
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
        let phone = try device(1)
        let tablet = try device(2)
        let id = try payment(in: phone).id ?? UUID()
        try await sync(phone, server)
        try await sync(tablet, server)
        
        try #require(try fetch(PaymentEntity.self, id, in: phone)).currencyCode = "EUR"
        try phone.save()
        try await pause()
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
        #expect(try SyncOutbox(context: tablet.context).parked().isEmpty)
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
        
        _ = try await SyncPass(stack: phone, transport: server, settings: nil, pushOnly: true) { true }.run()
        
        #expect(Array(await server.calls.dropFirst(before)) == ["push"])
        #expect(phone.pendingChanges() == 0)
    }
    
    @Test func failedChangesAreRetriedAndModelChangeResetsTheCursor() async throws {
        let server = MemorySyncServer()
        let phone = try device(1)
        _ = try payment(in: phone)
        try await sync(phone, server)
        _ = try payment(in: phone, name: "Spotify")
        try #require(try SyncOutbox(context: phone.context).all().first).isFailed = true
        try phone.save(mode: .untracked)
        try phone.prepareSync(model: "first")
        
        #expect(phone.failedChanges() == 0)
        #expect(try SyncOutbox(context: phone.context).state().cursor == 0)
        
        try await sync(phone, server)
        let cursor = try SyncOutbox(context: phone.context).state().cursor
        try phone.prepareSync(model: "first")
        #expect(try SyncOutbox(context: phone.context).state().cursor == cursor)
        try phone.prepareSync(model: "second")
        #expect(try SyncOutbox(context: phone.context).state().cursor == 0)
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
        try phone.prepareSync(model: "next launch")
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
        #expect(try SyncOutbox(context: fresh.context).parked().isEmpty)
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
        let phone = try device(1)
        let tablet = try device(2)
        let id = try payment(in: phone).id ?? UUID()
        let lossy = LossyTransport(server: server, drops: 1)
        
        await #expect(throws: URLError.self) {
            try await SyncPass(stack: phone, transport: lossy, settings: nil) { true }.run()
        }
        #expect(phone.pendingChanges() == 1)
        
        try await sync(tablet, server)
        tablet.context.delete(try #require(try fetch(PaymentEntity.self, id, in: tablet)))
        try tablet.save()
        try await sync(tablet, server)
        
        try await pause()
        try #require(try fetch(PaymentEntity.self, id, in: phone)).name = "Edited after the lost response"
        try phone.save()
        try await sync(phone, server)
        
        #expect(await server.record("payment", id)?.deleted == true)
        #expect(try fetch(PaymentEntity.self, id, in: phone) == nil)
        #expect(phone.pendingChanges() == 0)
    }
    
    @Test func lostResponseThenUnmarkedMonthStaysUnmarked() async throws {
        let server = MemorySyncServer()
        let phone = try device(1)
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
            try await SyncPass(stack: phone, transport: LossyTransport(server: server, drops: 1), settings: nil) { true }.run()
        }
        #expect(await server.record("paymentCharge", chargeID)?.payload["money"]?.object?["amount"] == .string("30"))
        
        try await pause()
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
        
        try await SyncPass(stack: phone, transport: transport, settings: nil) { true }.run()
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
        
        try await SyncPass(stack: phone, transport: transport, settings: nil) { true }.run()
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
        #expect(try SyncOutbox(context: fresh.context).parked().isEmpty)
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
        
        try await SyncPass(stack: phone, transport: server, settings: nil, didApply: { redraws += 1 }) { true }.run()
        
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
        let phone = SyncClock(tag: 1)
        let tablet = SyncClock(tag: 2)
        let now = Date(timeIntervalSince1970: 1_000)
        let seen = phone.next(after: 0, now: now.addingTimeInterval(60))
        
        let fromPhone = phone.next(after: seen, now: now)
        let fromTablet = tablet.next(after: seen, now: now)
        
        #expect(fromPhone > seen)
        #expect(fromTablet > seen)
        #expect(fromPhone != fromTablet)
    }
}
