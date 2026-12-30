//
//  DeletionCardFactoryTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
struct DeletionCardFactoryTests {
    private let before = MoneyValue(amount: 50_000, code: "RUB")
    private let after = MoneyValue(amount: 50_350, code: "RUB")
    
    @Test func onlyAStoredRecordCanBeDeletedAndShowsTheNewBalance() throws {
        let usage = try Usage()
        let coffee = try usage.spend(350, on: "2026-11-27", note: "Кофе")
        let targets = [WriteTarget(ref: .spend(coffee.id)), WriteTarget(ref: .spend(UUID()), done: true), WriteTarget(ref: .spend(UUID()))]
        let card = DeletionCard(type: .spend, rows: targets, balanceBefore: before, balanceAfter: after)
        let unknown = DeletionCard(type: .spend, rows: targets, balanceBefore: before)
        
        usage.run {
            let rows = list(of: card, in: usage).rows
            let change = String(format: L10n("Assistant.balanceChange"), usage.cardValues.text(.money(before)), usage.cardValues.text(.money(after)))
            
            #expect(rows.map { $0.button?.tap } == [.row(0), nil, nil])
            #expect(rows[0].button?.isDestructive == true)
            #expect(rows.map { $0.record?.openedRef } == [.spend(coffee.id), nil, nil])
            #expect(rows.map(\.effect) == [change, nil, nil])
            #expect(rows.map(\.status) == [
                nil,
                CardStatusItem(text: L10n("Assistant.deleted"), isDone: true),
                CardStatusItem(text: L10n("Assistant.gone"), isDone: false)
            ])
            #expect(list(of: unknown, in: usage).rows.allSatisfy { $0.effect == nil })
        }
    }
    
    @Test func oneButtonForAllCountsTheRowsThatAreLeft() throws {
        let usage = try Usage()
        let spends = try ["Кофе", "Обед", "Такси"].map { try usage.spend(350, on: "2026-11-27", note: $0) }
        let card = DeletionCard(type: .spend, rows: spends.map { WriteTarget(ref: .spend($0.id)) }, isBulk: true)
        
        try usage.spends.delete(spends[0])
        
        usage.run {
            let two = list(of: card, in: usage)
            
            #expect(two.button?.title == String(format: L10n("Assistant.deleteCount"), 2))
            #expect(two.button?.tap == .all)
            #expect(two.button?.isDestructive == true)
            #expect(two.button?.isProminent == true)
            #expect(two.rows.allSatisfy { $0.button == nil })
        }
        
        try usage.spends.delete(spends[1])
        let one = list(of: card, in: usage)
        
        #expect(one.button == nil)
        #expect(one.rows.map { $0.button?.tap } == [nil, nil, .row(2)])
        #expect(one.rows[2].button?.isProminent == true)
    }
    
    // MARK: - Which one
    
    @Test func onlyAnOpenChoiceAsksWhichOne() throws {
        let usage = try Usage.premium()
        let goals = try [usage.goal("Отпуск", target: 60_000, minutesAgo: 1), usage.goal("Машина", target: 900_000)]
        let rows = goals.map { WriteTarget(ref: .goal($0.id)) }
        
        usage.run {
            let choice = list(of: DeletionCard(type: .goal, rows: rows), in: usage)
            let every = list(of: DeletionCard(type: .goal, rows: rows, isEvery: true), in: usage)
            let single = list(of: DeletionCard(type: .goal, rows: [rows[0]]), in: usage)
            
            #expect(choice.title == L10n("Assistant.which"))
            #expect(every.title == nil)
            #expect(single.title == nil)
            #expect(every.rows.map { $0.button?.tap } == [.row(0), .row(1)])
            #expect(every.rows.allSatisfy { $0.button?.isProminent == false })
            #expect(single.rows.map { $0.button?.isProminent } == [true])
        }
    }
    
    @Test func aCutListOfEveryRecordNamesHowManyWereFound() throws {
        let usage = try Usage()
        let spends = try (0..<3).map { try usage.spend(Decimal(100 + $0), on: "2026-11-1\($0)", note: "Такси") }
        let rows = spends.map { WriteTarget(ref: .spend($0.id)) }
        let query = SearchQuery(intent: .find, kinds: [.spending], words: ["такси"], preset: .allTime)
        
        usage.run {
            let every = list(of: DeletionCard(type: .spend, rows: rows, isNarrowed: true, isEvery: true, total: 57, query: query), in: usage)
            let some = list(of: DeletionCard(type: .spend, rows: rows, isNarrowed: true, total: 57, query: query), in: usage)
            
            #expect(every.title == nil)
            #expect(every.note == String(format: L10n("Assistant.deletePart"), 3, 57))
            #expect(some.title == L10n("Assistant.which"))
            #expect(some.note == L10n("Assistant.narrow"))
        }
    }
    
    // MARK: - Done and locked
    
    @Test func aDeletedRecordKeepsItsName() throws {
        let usage = try Usage()
        let gone = WriteTarget(ref: .spend(UUID()), words: "Такси 300 RUB", name: "Такси", done: true)
        let old = WriteTarget(ref: .spend(UUID()), done: true)
        
        usage.run {
            let rows = list(of: DeletionCard(type: .spend, rows: [gone, old]), in: usage).rows
            
            #expect(rows.map { $0.record?.name } == ["Такси", nil])
            #expect(rows.first?.record?.content == .deleted(title: "Такси"))
            #expect(rows.allSatisfy { $0.record?.openedRef == nil && $0.button == nil })
            #expect(rows.allSatisfy { $0.status == CardStatusItem(text: L10n("Assistant.deleted"), isDone: true) })
        }
    }
    
    @Test func aRecordDeletedElsewhereKeepsItsName() throws {
        let usage = try Usage()
        let named = WriteTarget(ref: .spend(UUID()), words: "Такси 300 RUB", name: "Такси")
        let old = WriteTarget(ref: .spend(UUID()))
        
        usage.run {
            let rows = list(of: DeletionCard(type: .spend, rows: [named, old]), in: usage).rows
            
            #expect(rows.map { $0.record?.name } == ["Такси", nil])
            #expect(rows.first?.record?.content == .deleted(title: "Такси"))
            #expect(rows.allSatisfy { $0.button == nil && $0.status == CardStatusItem(text: L10n("Assistant.gone"), isDone: false) })
        }
    }
    
    @Test func aFinishedBulkDeleteBecomesOneLine() throws {
        let usage = try Usage()
        let done = (0..<3).map { WriteTarget(ref: .spend(UUID()), name: "Кафе \($0)", done: true) }
        let gone = [WriteTarget(ref: .spend(UUID()))]
        let coffee = try usage.spend(350, on: "2026-11-27", note: "Кофе")
        
        usage.run {
            let finished = list(of: DeletionCard(type: .spend, rows: done + gone, isBulk: true), in: usage)
            let vanished = list(of: DeletionCard(type: .spend, rows: gone + gone, isBulk: true), in: usage)
            let open = list(of: DeletionCard(type: .spend, rows: done + [WriteTarget(ref: .spend(coffee.id))], isBulk: true), in: usage)
            
            #expect(finished.rows.map { $0.record?.name } == [L10n("\(3) Chat.records")])
            #expect(finished.rows.map(\.status) == [CardStatusItem(text: L10n("Assistant.deleted"), isDone: true)])
            #expect(finished.button == nil)
            #expect(vanished.rows.map { $0.record?.name } == [L10n("\(2) Chat.records")])
            #expect(vanished.rows.map(\.status) == [CardStatusItem(text: L10n("Assistant.gone"), isDone: false)])
            #expect(open.rows.count == 4)
        }
    }
    
    @Test func aRecordOverTheFreeLimitIsShownLockedWithoutAButton() throws {
        let usage = try Usage.premium()
        _ = try usage.goal("Отпуск", target: 60_000, minutesAgo: 1)
        let car = try usage.goal("Машина", target: 900_000)
        usage.purchases.testTier = .free
        
        usage.run {
            let row = list(of: DeletionCard(type: .goal, rows: [WriteTarget(ref: .goal(car.id))]), in: usage).rows.first
            
            #expect(row?.record?.isLocked == true)
            #expect(row?.button == nil)
            #expect(row?.status == nil)
        }
    }
    
    // MARK: - Nothing found
    
    @Test func anEmptyCardSaysWhatWasLookedForAndOffersAllTime() throws {
        let usage = try Usage()
        let trips = try usage.categories.add(name: "Поездки", kind: .spending)
        let words = SearchQuery(intent: .find, kinds: [.spending], words: ["такси"], from: "2026-11-22", to: "2026-11-22")
        let month = SearchQuery(intent: .find, kinds: [.spending], categoryIDs: [trips], from: "2026-11-01", to: "2026-11-15")
        let always = SearchQuery(intent: .find, kinds: [.spending], words: ["такси"], preset: .allTime)
        
        try usage.run {
            let periods = CardPeriodFormatter(locale: usage.cardValues.locale, calendar: Fixture.calendar, now: Usage.now)
            let day = periods.text(from: Fixture.day("2026-11-22"), to: Fixture.day("2026-11-22"))
            let span = periods.text(from: Fixture.day("2026-11-01"), to: Fixture.day("2026-11-15"))
            let lists = [words, month, always, nil].map { list(of: DeletionCard(type: .spend, rows: [], query: $0), in: usage) }
            
            #expect(lists.map(\.emptyText) == [
                String(format: L10n("Assistant.empty.day"), "такси", day),
                String(format: L10n("Assistant.empty.period"), "Поездки", span),
                String(format: L10n("Assistant.empty.word"), "такси"),
                CommonTitles().noResults
            ])
            #expect(lists.map { $0.search?.title } == [L10n("Assistant.searchAllTime"), L10n("Assistant.searchAllTime"), nil, nil])
            
            let op = try #require(lists[0].search?.op)
            #expect(op.kind == .search)
            #expect(op.words == ["такси"])
            #expect(op.span == .all)
            #expect(op.from.isEmpty && op.to.isEmpty)
        }
    }
    
    // MARK: - Helpers
    
    private func list(of card: DeletionCard, in usage: Usage) -> WriteListItem {
        usage.run {
            let factory = DeletionCardFactory(
                writer: usage.cardWriter(),
                rows: usage.cardRows(),
                values: usage.cardValues,
                ops: { CardOpFactory(calendar: Fixture.calendar, now: Usage.now) }
            )
            return factory.item(for: card, id: UUID()).list
        }
    }
}
