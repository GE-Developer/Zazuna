//
//  BalanceStoreTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import CoreData
import Foundation
import Testing

@MainActor
@Suite(.timeLimit(.minutes(5)))
struct BalanceStoreTests {
    private func record(_ amount: Decimal = 50_000, code: String = "RUB", on day: String = "2026-12-14", minute: Int = 9 * 60) -> BalanceRecord {
        BalanceRecord(amount: amount, currencyCode: code, day: Fixture.day(day), createdAt: Fixture.day(day).addingTimeInterval(TimeInterval(minute * 60)))
    }
    
    private func shift(_ amount: Decimal, after record: BalanceRecord, item: UUID = UUID()) -> BalanceShift {
        BalanceShift(item: item, record: BalanceRecord(id: .shift(of: item, after: record.id), amount: amount, currencyCode: "RUB", day: record.day, createdAt: record.createdAt.addingTimeInterval(1)))
    }
    
    @Test func savedRecordReadsBackWithItsDayMomentAndSignedAmount() throws {
        let stack = memoryStack()
        let amount = try #require(Decimal(string: "-1250.5"))
        let saved = record(amount, code: "GEL", minute: 10 * 60 + 42)
        try BalanceStore(stack: stack).save(saved)
        
        let loaded = try #require(BalanceStore(stack: stack).record(id: saved.id))
        
        #expect(loaded == saved)
        #expect(loaded.amount == amount)
        #expect(loaded.currencyCode == "GEL")
        #expect(loaded.day == Fixture.day("2026-12-14"))
        #expect(loaded.createdAt == Fixture.day("2026-12-14").addingTimeInterval(TimeInterval((10 * 60 + 42) * 60)))
        #expect(try stack.first(BalanceEntity.self, id: saved.id)?.day == "2026-12-14")
    }
    
    @Test func nowGivesTheStartOfItsDayAndItsMoment() {
        let now = Fixture.day("2026-12-14").addingTimeInterval(TimeInterval((10 * 60 + 42) * 60))
        let created = BalanceRecord(amount: 0, currencyCode: "RUB", now: now, calendar: Fixture.calendar)
        
        #expect(created.day == Fixture.day("2026-12-14"))
        #expect(created.createdAt == now)
    }
    
    @Test func recordsAreOrderedByDayThenMoment() throws {
        let store = BalanceStore(stack: memoryStack())
        let first = record(50_000, on: "2026-12-01", minute: 20 * 60)
        let second = record(48_000, on: "2026-12-14", minute: 9 * 60)
        let third = record(47_500, on: "2026-12-14", minute: 18 * 60)
        
        for item in [third, second, first] {
            try store.save(item)
        }
        
        #expect(store.records.map(\.id) == [first.id, second.id, third.id])
        #expect(store.start == first)
        #expect(store.records.last == third)
        #expect(store.hasRecords)
    }
    
    @Test func sameMomentIsOrderedByID() {
        let day = Fixture.day("2026-12-14")
        let moment = day.addingTimeInterval(9 * 3_600)
        let lower = BalanceRecord(id: UUID(uuidString: "00000000-0000-0000-0000-000000000001") ?? UUID(), amount: 1, currencyCode: "RUB", day: day, createdAt: moment)
        let higher = BalanceRecord(id: UUID(uuidString: "00000000-0000-0000-0000-000000000002") ?? UUID(), amount: 1, currencyCode: "RUB", day: day, createdAt: moment)
        
        #expect(BalanceRecord.isOrdered(lower, higher))
        #expect(!BalanceRecord.isOrdered(higher, lower))
        #expect(!BalanceRecord.isOrdered(lower, lower))
    }
    
    @Test func editKeepsTheDayAndMoment() throws {
        let stack = memoryStack()
        let store = BalanceStore(stack: stack)
        var saved = record(50_000, minute: 9 * 60)
        try store.save(saved)
        
        saved.amount = -300
        saved.currencyCode = "USD"
        try store.save(saved)
        
        let loaded = try #require(BalanceStore(stack: stack).record(id: saved.id))
        
        #expect(store.records.count == 1)
        #expect(try stack.count(of: BalanceEntity.self) == 1)
        #expect(loaded.amount == -300)
        #expect(loaded.currencyCode == "USD")
        #expect(loaded.day == Fixture.day("2026-12-14"))
        #expect(loaded.createdAt == Fixture.day("2026-12-14").addingTimeInterval(9 * 3_600))
    }
    
    @Test func deleteRemovesTheRecordAndThePreviousBecomesLatest() throws {
        let stack = memoryStack()
        let store = BalanceStore(stack: stack)
        let start = record(50_000, minute: 9 * 60)
        let adjustment = record(48_000, minute: 18 * 60)
        try store.save(start)
        try store.save(adjustment)
        let revision = store.revision
        
        try store.delete(adjustment)
        
        #expect(store.records == [start])
        #expect(store.records.last == start)
        #expect(store.record(id: adjustment.id) == nil)
        #expect(store.revision == revision + 1)
        #expect(try stack.count(of: BalanceEntity.self) == 1)
    }
    
    @Test func eraseLeavesNoRecords() throws {
        let stack = try Fixture.syncDevice(1)
        let store = BalanceStore(stack: stack)
        try store.save(record())
        
        stack.erase()
        
        #expect(stack.isReady)
        #expect(store.records.isEmpty)
        #expect(!store.hasRecords)
        #expect(store.records.last == nil)
        #expect(try stack.count(of: BalanceEntity.self) == 0)
    }
    
    @Test func balanceRecordAloneCountsAsData() throws {
        let stack = Fixture.seededStack()
        
        #expect(!stack.hasRecords(besides: [CategoryEntity.self]))
        
        try BalanceStore(stack: stack).save(record())
        
        #expect(stack.hasRecords(besides: [CategoryEntity.self]))
    }
    
    @Test func editingOnlyTheAmountQueuesOnlyTheMoneyUnit() async throws {
        let stack = try Fixture.syncDevice(1)
        let store = BalanceStore(stack: stack)
        var saved = record()
        try store.save(saved)
        _ = try await SyncPass(stack: stack, transport: MemorySyncServer(), settings: nil) { true }.run()
        
        #expect(stack.pendingChanges() == 0)
        
        saved.amount = 51_000
        try store.save(saved)
        
        let rows = try SyncOutbox(context: stack.context).all()
        let row = try #require(rows.first)
        
        #expect(rows.count == 1)
        #expect(row.recordType == SyncEntity.balance.rawValue)
        #expect(row.recordID == saved.id)
        #expect(row.kind == SyncChangeKind.patch.rawValue)
        #expect(Set(SyncOutbox.stamps(of: row).keys) == ["money"])
    }
    
    @Test func editWithAShiftedDayKeepsTheStoredDayAndMoment() async throws {
        let stack = try Fixture.syncDevice(1)
        let store = BalanceStore(stack: stack)
        var saved = record()
        let moment = saved.createdAt
        try store.save(saved)
        _ = try await SyncPass(stack: stack, transport: MemorySyncServer(), settings: nil) { true }.run()
        
        #expect(stack.pendingChanges() == 0)
        
        saved.amount = 49_000
        saved.day = saved.day.addingTimeInterval(-6 * 3_600)
        saved.createdAt = moment.addingTimeInterval(-12 * 3_600)
        try store.save(saved)
        
        let entity = try #require(try stack.first(BalanceEntity.self, id: saved.id))
        let loaded = try #require(store.record(id: saved.id))
        let rows = try SyncOutbox(context: stack.context).all()
        let row = try #require(rows.first)
        
        #expect(Fixture.calendar.dayString(from: saved.day) == "2026-12-13")
        #expect(entity.day == "2026-12-14")
        #expect(entity.createdAt == moment)
        #expect(loaded.day == Fixture.day("2026-12-14"))
        #expect(loaded.createdAt == moment)
        #expect(loaded.amount == 49_000)
        #expect(rows.count == 1)
        #expect(row.kind == SyncChangeKind.patch.rawValue)
        #expect(Set(SyncOutbox.stamps(of: row).keys) == ["money"])
    }
    
    @Test func isStartIsTheEarliestRecord() throws {
        let store = BalanceStore(stack: memoryStack())
        let start = record(50_000, on: "2026-12-01")
        let adjustment = record(48_000, on: "2026-12-14")
        try store.save(adjustment)
        try store.save(start)
        
        #expect(store.isStart(start))
        #expect(!store.isStart(adjustment))
        
        try store.delete(start)
        
        #expect(store.isStart(adjustment))
        #expect(store.start == adjustment)
    }
    
    @Test func shiftsStayOutOfTheHistory() throws {
        let stack = memoryStack()
        let store = BalanceStore(stack: stack)
        let start = record()
        try store.save(start)
        let kept = shift(-799, after: start)
        try store.stage([kept])
        try stack.save()
        store.refresh()
        
        #expect(store.records == [start])
        #expect(store.shifts == [kept])
        #expect(store.start == start)
        #expect(store.records.last == start)
        #expect(store.record(id: kept.record.id) == nil)
        #expect(store.isStart(start))
        
        try store.delete(start)
        
        #expect(!store.hasRecords)
        #expect(store.records.last == nil)
        #expect(store.shifts == [kept])
    }
    
    @Test func stagingAloneSavesNothing() throws {
        let stack = memoryStack()
        let store = BalanceStore(stack: stack)
        let kept = shift(-799, after: record())
        
        try store.stage([kept])
        
        #expect(stack.context.hasChanges)
        #expect(stack.context.insertedObjects.count == 1)
        
        stack.context.rollback()
        
        #expect(try stack.count(of: BalanceEntity.self) == 0)
    }
    
    @Test func stagingSkipsAnIDThatExists() throws {
        let stack = memoryStack()
        let store = BalanceStore(stack: stack)
        let kept = shift(-799, after: record())
        
        try store.stage([kept, kept])
        try stack.save()
        
        #expect(try stack.count(of: BalanceEntity.self) == 1)
        
        try store.stage([kept])
        try stack.save()
        
        #expect(try stack.count(of: BalanceEntity.self) == 1)
    }
    
    @Test func stagingWithReplacementRewritesOnlyThatItemsShifts() throws {
        let stack = memoryStack()
        let store = BalanceStore(stack: stack)
        let start = record()
        let adjustment = record(on: "2026-12-20")
        let netflix = UUID()
        let older = shift(-799, after: start, item: netflix)
        let other = shift(-500, after: start)
        try store.save(start)
        try store.save(adjustment)
        try store.stage([older, shift(-799, after: adjustment, item: netflix), other])
        try stack.save()
        
        let newer = shift(-1_598, after: start, item: netflix)
        try store.stage([newer], replacing: netflix)
        try stack.save()
        store.refresh()
        
        #expect(newer.record.id == older.record.id)
        #expect(store.records == [start, adjustment])
        #expect(Set(store.shifts) == [newer, other])
        #expect(try stack.count(of: BalanceEntity.self) == 4)
    }
    
    @Test func shiftReadsBackWithItsItemDayAndMoment() throws {
        let stack = try Fixture.syncDevice(1)
        let kept = shift(-799, after: record())
        try BalanceStore(stack: stack).stage([kept])
        try stack.save()
        
        let loaded = BalanceStore(stack: stack)
        let entity = try #require(try stack.first(BalanceEntity.self, id: kept.record.id))
        
        #expect(loaded.shifts == [kept])
        #expect(loaded.records.isEmpty)
        #expect(entity.deletedItem == kept.item)
        #expect(entity.day == "2026-12-14")
    }
    
    @Test func shiftQueuesOneInsertWithItsItem() async throws {
        let stack = try Fixture.syncDevice(1)
        let store = BalanceStore(stack: stack)
        _ = try await SyncPass(stack: stack, transport: MemorySyncServer(), settings: nil) { true }.run()
        
        #expect(stack.pendingChanges() == 0)
        
        let kept = shift(-799, after: record())
        try store.stage([kept])
        try stack.save()
        
        let rows = try SyncOutbox(context: stack.context).all()
        let row = try #require(rows.first)
        
        #expect(rows.count == 1)
        #expect(row.recordType == SyncEntity.balance.rawValue)
        #expect(row.kind == SyncChangeKind.insert.rawValue)
        #expect(row.recordID == kept.record.id)
        #expect(Set(SyncOutbox.stamps(of: row).keys) == ["money", "day", "createdAt", "deletedItem"])
    }
    
    @Test func replacingQueuesOnlyTheNewMoneyAndRemovesTheRest() async throws {
        let stack = try Fixture.syncDevice(1)
        let store = BalanceStore(stack: stack)
        let start = record()
        let netflix = UUID()
        let older = shift(-799, after: start, item: netflix)
        let orphan = shift(-799, after: record(on: "2026-12-20"), item: netflix)
        try store.stage([older, orphan])
        try stack.save()
        _ = try await SyncPass(stack: stack, transport: MemorySyncServer(), settings: nil) { true }.run()
        
        #expect(stack.pendingChanges() == 0)
        
        try store.stage([shift(-1_598, after: start, item: netflix)], replacing: netflix)
        try stack.save()
        
        let rows = try SyncOutbox(context: stack.context).all()
        let patch = try #require(rows.first { $0.recordID == older.record.id })
        let removal = try #require(rows.first { $0.recordID == orphan.record.id })
        
        #expect(rows.count == 2)
        #expect(patch.kind == SyncChangeKind.patch.rawValue)
        #expect(Set(SyncOutbox.stamps(of: patch).keys) == ["money"])
        #expect(removal.kind == SyncChangeKind.delete.rawValue)
    }
    
    @Test func eraseRemovesShifts() throws {
        let stack = try Fixture.syncDevice(1)
        let store = BalanceStore(stack: stack)
        try store.stage([shift(-799, after: record())])
        try stack.save()
        store.refresh()
        
        #expect(store.shifts.count == 1)
        
        stack.erase()
        
        #expect(store.shifts.isEmpty)
        #expect(try stack.count(of: BalanceEntity.self) == 0)
    }
}
