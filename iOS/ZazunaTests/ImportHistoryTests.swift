//
//  ImportHistoryTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
struct ImportHistoryTests {
    private func newRecord() -> ImportRecord {
        ImportRecord(spendIDs: [], incomeIDs: [], paymentIDs: [], id: UUID(), date: Usage.now, files: ["statement.pdf"])
    }
    
    private func newURL() throws -> URL {
        try TestPlace.folder().appending(path: "Imports.json")
    }
    
    private func stored(at url: URL) async throws -> [ImportRecord] {
        _ = await StorageQueue.value { true }
        return try JSONDecoder().decode([ImportRecord].self, from: Data(contentsOf: url))
    }
    
    @Test func addBeforeTheLoadKeepsTheStoredRecords() async throws {
        let url = try newURL()
        let old = newRecord()
        try JSONEncoder().encode([old]).write(to: url)
        let history = ImportHistoryStore(url: url)
        let new = newRecord()
        
        await history.add(new, from: history.generation)
        
        let saved = try await stored(at: url)
        
        #expect(history.records.map(\.id) == [new.id, old.id])
        #expect(saved.map(\.id) == [new.id, old.id])
    }
    
    @Test func lateAddAfterResetIsDropped() async throws {
        let url = try newURL()
        let history = ImportHistoryStore(url: url)
        let generation = history.generation
        
        history.reset()
        await history.add(newRecord(), from: generation)
        
        let saved = try await stored(at: url)
        
        #expect(history.records.isEmpty)
        #expect(saved.isEmpty)
    }
    
    @Test func forgettingClearsTheMemoryAndKeepsTheFile() async throws {
        let url = try newURL()
        let history = ImportHistoryStore(url: url)
        let record = newRecord()
        let generation = history.generation
        await history.add(record, from: generation)
        
        history.forget()
        
        #expect(history.records.isEmpty)
        
        await history.add(newRecord(), from: generation)
        let saved = try await stored(at: url)
        
        #expect(saved.map(\.id) == [record.id])
    }
    
    @Test func undoDeletesTheRowsAndTheEntry() async throws {
        let usage = try Usage()
        let url = try newURL()
        let history = ImportHistoryStore(url: url)
        var record = newRecord()
        try await usage.spends.insert([Fixture.record(.spending, 300, on: "2026-11-03")]) { record.spendIDs += $0 }
        try await usage.incomes.insert([Fixture.record(.income, 900, on: "2026-11-04")]) { record.incomeIDs += $0 }
        record.paymentIDs = try usage.payments.insert([Fixture.payment(name: "Netflix")])
        await history.add(record, from: history.generation)
        
        let isDeleted = try await usage.run { try await history.undo(record) }
        
        let saved = try await stored(at: url)
        
        #expect(isDeleted)
        #expect(usage.spends.allSpends().isEmpty)
        #expect(usage.incomes.allSpends().isEmpty)
        #expect(usage.payments.payments.isEmpty)
        #expect(history.records.isEmpty)
        #expect(!history.isUndoing)
        #expect(saved.isEmpty)
    }
}
