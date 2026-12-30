//
//  JournalSearchTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
@Suite(.timeLimit(.minutes(5)))
struct JournalSearchTests {
    private func notes(_ journal: SpendJournalViewModel) -> [String] {
        journal.foundDays.flatMap(\.items).map(\.spend.note)
    }
    
    @Test func searchFindsNotesAndCategoriesOffMain() async throws {
        let usage = try Usage()
        let cafe = try usage.categories.add(name: "Кафе", kind: .spending)
        try usage.spends.save(Fixture.record(.spending, 300, on: "2026-11-03", note: "Кафе у дома"))
        try usage.spends.save(Fixture.record(.spending, 450, on: "2026-11-04", note: "Такси", categoryID: cafe))
        try usage.spends.save(Fixture.record(.spending, 500, on: "2026-11-05", note: "Продукты"))
        try usage.incomes.save(Fixture.record(.income, 900, on: "2026-11-06", note: "Кафе"))
        let journal = usage.run { SpendJournalViewModel() }
        
        await journal.search("кафе")
        
        #expect(notes(journal) == ["Такси", "Кафе у дома"])
    }
    
    @Test func searchKeyChangesAfterAnEditADeleteAndARename() throws {
        let usage = try Usage()
        let cafe = try usage.categories.add(name: "Кафе", kind: .spending)
        var coffee = try usage.spend(300, on: "2026-11-03", note: "Кофе")
        let journal = usage.run { SpendJournalViewModel() }
        let start = journal.searchKey(for: "коф")
        
        coffee.note = "Кофе с другом"
        try usage.spends.save(coffee)
        let edited = journal.searchKey(for: "коф")
        try usage.spends.delete(coffee)
        let deleted = journal.searchKey(for: "коф")
        var category = try #require(usage.categories.category(id: cafe))
        category.customName = "Кофейня"
        try usage.categories.save(category)
        
        #expect(edited != start)
        #expect(deleted != edited)
        #expect(journal.searchKey(for: "коф") != deleted)
        #expect(journal.searchKey(for: "кофе") != journal.searchKey(for: "коф"))
    }
    
    @Test func emptyQueryClearsTheResults() async throws {
        let usage = try Usage()
        _ = try usage.spend(300, on: "2026-11-03", note: "Кофе")
        let journal = usage.run { SpendJournalViewModel() }
        
        await journal.search("кофе")
        
        #expect(notes(journal) == ["Кофе"])
        
        await journal.search("")
        
        #expect(journal.foundDays.isEmpty)
        #expect(journal.foundQuery == nil)
    }
    
    @Test func noResultsStayUntilTheNextSearchFinishes() async throws {
        let usage = try Usage()
        _ = try usage.spend(300, on: "2026-11-03", note: "Кофе")
        let journal = usage.run { SpendJournalViewModel() }
        
        #expect(!journal.showsNoResults)
        
        await journal.search("чай")
        
        #expect(journal.foundDays.isEmpty)
        #expect(journal.showsNoResults)
        
        let typing = Task { await journal.search("чайник") }
        typing.cancel()
        await typing.value
        
        #expect(journal.foundDays.isEmpty)
        #expect(journal.showsNoResults)
        
        await journal.search("")
        
        #expect(!journal.showsNoResults)
    }
    
    @Test func deletingAFoundRowRemovesItAtOnce() async throws {
        let usage = try Usage()
        _ = try usage.spend(300, on: "2026-11-03", note: "Кофе")
        _ = try usage.spend(500, on: "2026-11-04", note: "Кофе с собой")
        let journal = usage.run { SpendJournalViewModel() }
        
        await journal.search("кофе")
        let item = try #require(journal.foundDays.first?.items.first)
        #expect(usage.run { journal.actions.delete(item) })
        
        #expect(notes(journal) == ["Кофе"])
    }
    
    @Test func foundRowsFollowTheDay() async throws {
        let usage = try Usage()
        _ = try usage.spend(300, on: "2026-11-28", note: "Кофе")
        let journal = usage.run { SpendJournalViewModel() }
        
        await journal.search("кофе")
        
        #expect(journal.foundDays.map(\.title) == [L10n("Spends.today")])
        
        usage.run(at: Fixture.moment("2026-11-29", 9)) { journal.refreshToday() }
        
        #expect(journal.foundDays.map(\.title) == [L10n("Spends.yesterday")])
        #expect(notes(journal) == ["Кофе"])
    }
}
