//
//  ChunkedSaveTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import CoreData
import Foundation
import Testing

@MainActor
struct ChunkedSaveTests {
    private func records(_ count: Int, _ kind: JournalKind = .spending, categoryID: UUID? = nil) -> [Spend] {
        (0..<count).map { index in
            Fixture.record(kind, Decimal(index + 1), on: "2026-11-20", note: "Запись \(index)", categoryID: categoryID)
        }
    }
    
    @Test func insertOf120SavesInThreeChunksAndRefreshesOnce() async throws {
        let usage = try Usage()
        let revision = usage.spends.revision
        var chunks: [Int] = []
        
        try await usage.spends.insert(records(120)) { chunks.append($0.count) }
        
        #expect(chunks == [50, 50, 20])
        #expect(usage.spends.revision == revision + 1)
        #expect(usage.spends.count() == 120)
        #expect(usage.stack.pendingChanges() == 120)
    }
    
    @Test func insertSkipsStoredIDsOfEitherKind() async throws {
        let usage = try Usage()
        let spend = Fixture.record(.spending, 300, on: "2026-11-03")
        let income = Fixture.record(.income, 900, on: "2026-11-04")
        let newIncome = Fixture.record(.income, 1_000, on: "2026-11-05")
        let newSpend = Fixture.record(.spending, 400, on: "2026-11-06")
        try usage.spends.save(spend)
        try usage.incomes.save(income)
        var addedIncomes: [UUID] = []
        var addedSpends: [UUID] = []
        
        try await usage.incomes.insert([spend, newIncome]) { addedIncomes += $0 }
        try await usage.spends.insert([income, newSpend]) { addedSpends += $0 }
        
        #expect(addedIncomes == [newIncome.id])
        #expect(addedSpends == [newSpend.id])
        #expect(Set(usage.spends.allSpends().map(\.id)) == [spend.id, newSpend.id])
        #expect(Set(usage.incomes.allSpends().map(\.id)) == [income.id, newIncome.id])
        #expect(try usage.stack.count(of: SpendEntity.self) == 4)
    }
    
    @Test func eraseBetweenChunksWritesNothingIntoTheNewStore() async throws {
        let usage = try Usage()
        let stack = usage.stack
        var chunks = 0
        
        await #expect(throws: CancellationError.self) {
            try await usage.spends.insert(records(120)) { _ in
                chunks += 1
                stack.erase()
            }
        }
        
        #expect(chunks == 1)
        #expect(try stack.count(of: SpendEntity.self) == 0)
        #expect(stack.pendingChanges() == 0)
    }
    
    @Test func failingChunkKeepsTheEarlierChunks() async throws {
        let usage = try Usage()
        var written: [UUID] = []
        
        await #expect(throws: CocoaError.self) {
            try await usage.stack.saveInChunks(records(5), size: 2) { chunk in
                guard written.isEmpty else { throw CocoaError(.fileWriteUnknown) }
                
                for spend in chunk {
                    try usage.spends.save(spend)
                }
                written += chunk.map(\.id)
            }
        }
        
        #expect(written.count == 2)
        #expect(Set(usage.spends.allSpends().map(\.id)) == Set(written))
    }
    
    @Test func categoryDeleteNullifiesInChunksThenDeletes() async throws {
        let usage = try Usage()
        let cafeID = try usage.categories.add(name: "Кафе", kind: .spending)
        let cafe = try #require(usage.categories.category(id: cafeID))
        try await usage.spends.insert(records(250, categoryID: cafeID)) { _ in }
        try usage.stack.fetch(SyncChangeEntity.self, sortedBy: []).forEach { usage.stack.context.delete($0) }
        try usage.stack.save(mode: .untracked)
        var saves = 0
        usage.stack.onLocalChange { saves += 1 }
        
        try await usage.categories.delete(cafe)
        
        let rows = try SyncOutbox(context: usage.stack.context).all()
        let patches = rows.filter { $0.recordType == SyncEntity.spend.rawValue }
        let categoryRows = rows.filter { $0.recordType == SyncEntity.category.rawValue }
        
        #expect(saves == 4)
        #expect(usage.categories.category(id: cafeID) == nil)
        #expect(try usage.stack.count(of: SpendEntity.self) == 250)
        #expect(try usage.stack.count(of: SpendEntity.self, predicate: NSPredicate(format: "category != nil")) == 0)
        #expect(patches.count == 250)
        #expect(patches.allSatisfy { $0.kind == SyncChangeKind.patch.rawValue && Set(SyncOutbox.stamps(of: $0).keys) == ["categoryID"] })
        #expect(categoryRows.map(\.recordID) == [cafeID])
        #expect(categoryRows.map(\.kind) == [SyncChangeKind.delete.rawValue])
    }
}
