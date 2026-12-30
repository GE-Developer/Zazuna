//
//  StoreReaderTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import CoreData
import Foundation
import Testing

@MainActor
struct StoreReaderTests {
    private func journal(of kind: JournalKind, in usage: Usage) -> SpendStore {
        kind == .spending ? usage.spends : usage.incomes
    }
    
    @Test func readRunsOffTheMainThread() async throws {
        let usage = try Usage()
        
        let isMainThread = try await usage.stack.read { _ in Thread.isMainThread }
        
        #expect(!isMainThread)
    }
    
    @Test(arguments: JournalKind.allCases)
    func loadMatchesTheMainThreadReads(kind: JournalKind) async throws {
        let usage = try Usage()
        let store = journal(of: kind, in: usage)
        let since = "2026-10-01"
        
        for (index, day) in ["2026-09-30", "2026-10-01", "2026-10-15", "2026-11-02"].enumerated() {
            _ = try usage.spend(Decimal(index + 1), on: day, kind: kind)
        }
        _ = try usage.spend(500, on: "2026-10-20", kind: kind == .spending ? .income : .spending)
        
        let all = store.allSpends()
        let recent = all.filter { Fixture.calendar.dayString(from: $0.day) >= since }
        
        #expect(all.count == 4)
        #expect(recent.count == 3)
        #expect(try await store.load().map(\.id) == all.map(\.id))
        #expect(try await store.load(since: since).map(\.id) == recent.map(\.id))
    }
    
    @Test func loadSearchFindsNotesAndCategories() async throws {
        let usage = try Usage()
        let cafe = try usage.categories.add(name: "Кафе", kind: .spending)
        let salary = Fixture.plan()
        try usage.plans.save(salary)
        try usage.spends.save(Fixture.record(.spending, 300, on: "2026-11-03", note: "Кофе с другом"))
        try usage.spends.save(Fixture.record(.spending, 450, on: "2026-11-04", note: "Такси", categoryID: cafe))
        try usage.spends.save(Fixture.record(.spending, 500, on: "2026-11-05", note: "Продукты"))
        try usage.incomes.save(Fixture.record(.income, 900, on: "2026-11-06", note: "Кофейня"))
        try usage.incomes.save(Fixture.record(.income, 90_000, on: "2026-11-05", note: "Кофе", plan: salary, planDay: "2026-11-05"))
        
        #expect(try await usage.spends.loadSearch("КОФЕ", categoryIDs: [cafe]).map(\.note) == ["Такси", "Кофе с другом"])
        #expect(try await usage.spends.loadSearch("такси", categoryIDs: []).map(\.note) == ["Такси"])
        #expect(try await usage.incomes.loadSearch("кофе", categoryIDs: []).map(\.note) == ["Кофейня"])
    }
    
    @Test func countFollowsSavesAndDeletes() throws {
        let usage = try Usage()
        
        #expect(usage.spends.count() == 0)
        
        let first = try usage.spend(100, on: "2026-11-03")
        _ = try usage.spend(200, on: "2026-11-04")
        _ = try usage.spend(300, on: "2026-11-05", kind: .income)
        
        #expect(usage.spends.count() == 2)
        #expect(usage.incomes.count() == 1)
        
        try usage.spends.delete(first)
        
        #expect(usage.spends.count() == 1)
        #expect(usage.incomes.count() == 1)
    }
    
    @Test func readAfterAnEraseSeesTheNewStore() async throws {
        let usage = try Usage()
        let stack = usage.stack
        _ = try usage.spend(100, on: "2026-11-03")
        
        let count = try await stack.read { context in
            let count = try context.count(for: NSFetchRequest<SpendEntity>(entityName: "SpendEntity"))
            if count > 0 {
                DispatchQueue.main.sync {
                    MainActor.assumeIsolated { stack.erase() }
                }
            }
            return count
        }
        
        #expect(count == 0)
        #expect(try await usage.spends.load().isEmpty)
    }
    
    @Test func eraseBumpsTheGeneration() throws {
        let usage = try Usage()
        let generation = usage.stack.storeGeneration
        
        usage.stack.erase()
        
        #expect(usage.stack.storeGeneration == generation + 1)
        
        try usage.stack.resetData(epoch: 1)
        
        #expect(usage.stack.storeGeneration == generation + 2)
    }
}
