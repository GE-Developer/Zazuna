//
//  CardOpFactoryTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
struct CardOpFactoryTests {
    @Test func aFilterPointsAtItsOwnRecords() throws {
        let usage = try Usage()
        _ = try usage.payment("Netflix", 799, first: "2026-10-05", minutesAgo: 2)
        let spotify = try usage.payment("Spotify", 199, first: "2026-10-06", minutesAgo: 1)
        let category = try #require(usage.categories.categories.last { $0.kind == .subscription })
        let query = SearchQuery(intent: .find, categoryIDs: [category.id], paymentIDs: [spotify.id], from: "2026-11-01", to: "2026-11-28", minAmount: 100)
        
        try usage.run {
            let op = try #require(factory().search(query))
            let maps = maps()
            
            #expect(op.payments.map { maps.payments[$0] } == [spotify.id])
            #expect(op.categories.map { maps.categories[$0] } == [category.id])
            #expect(op.intent == .find)
            #expect([op.from, op.to, op.minAmount, op.maxAmount] == ["2026-11-01", "2026-11-28", "100", ""])
        }
    }
    
    @Test func aSearchSurvivesTheWayToAnOperationAndBack() throws {
        let usage = try Usage()
        let netflix = try usage.payment("Netflix", 799, first: "2026-10-05")
        let category = try #require(usage.categories.categories.first { $0.kind == .spending })
        let ranking = SearchQuery(
            intent: .find,
            kinds: [.spending, .subscription],
            categoryIDs: [category.id],
            paymentIDs: [netflix.id],
            words: ["кофе"],
            except: true,
            from: "2026-10-01",
            to: "2026-11-28",
            minAmount: Decimal(string: "9.99"),
            maxAmount: 500,
            currency: "USD",
            toCurrency: "EUR",
            sort: .largest,
            limit: 5,
            skip: 2,
            group: .week
        )
        let comparison = SearchQuery(
            intent: .compare,
            from: "2026-11-01",
            to: "2026-11-28",
            compareFrom: "2026-10-01",
            compareTo: "2026-10-28",
            toCurrency: "EUR",
            group: .category
        )
        let allTime = SearchQuery(intent: .find, kinds: [.spending], words: ["taxi"], preset: .allTime)
        
        try usage.run {
            for query in [ranking, comparison, allTime] {
                let op = try #require(factory().search(query))
                
                #expect(SearchTool.query(of: op, maps: maps(), today: Usage.now, calendar: Fixture.calendar) == query)
            }
        }
    }
    
    @Test func aFilterOnADeletedRecordHasNoOperation() throws {
        let usage = try Usage()
        let netflix = try usage.payment("Netflix", 799, first: "2026-10-05")
        let query = SearchQuery(paymentIDs: [netflix.id])
        let category = SearchQuery(categoryIDs: [UUID()])
        
        #expect(usage.run { factory().search(query) } != nil)
        #expect(usage.run { factory().search(category) } == nil)
        
        try usage.payments.delete(netflix)
        
        #expect(usage.run { factory().search(query) } == nil)
        #expect(usage.run { factory().search(SearchQuery()) } != nil)
    }
    
    @Test func aCardOfOneRecordIsRepeatedOnlyWhileTheRecordExists() throws {
        let usage = try Usage.premium()
        _ = try usage.goal("Отпуск", minutesAgo: 2)
        let car = try usage.goal("Машина", minutesAgo: 1)
        
        try usage.run {
            let op = try #require(factory().show(card(.goals, target: .goal(car.id))))
            
            #expect(maps().goals[op.ref] == car.id)
            #expect(factory().show(card(.goals))?.ref == 0)
        }
        
        try usage.goals.delete(car)
        
        #expect(usage.run { factory().show(card(.goals, target: .goal(car.id))) } == nil)
        #expect(usage.run { factory().show(card(.goals)) } != nil)
    }
    
    @Test func aListOfDebtsIsRepeatedForItsSide() throws {
        let usage = try Usage()
        let list = ShowCard(type: .debts, query: ShowQuery(debtKind: .lent), day: "2026-11-28")
        
        #expect(usage.run { factory().show(list) }?.direction == .lent)
        #expect(usage.run { factory().show(card(.debts)) }?.direction == nil)
    }
    
    @Test func whatACardAskedForIsAskedAgain() throws {
        let usage = try Usage()
        let query = ShowQuery(from: "2026-11-01", to: "2026-11-28", date: "2027-01-31", days: 7, amount: MoneyValue(amount: Decimal(string: "199.9")!, code: "EUR"), toCurrency: "USD")
        let op = usage.run { factory().show(ShowCard(type: .outlook, query: query, day: "2026-11-28")) }
        
        #expect(op == AssistantOp(
            kind: .show,
            type: "outlook",
            from: "2026-11-01",
            to: "2026-11-28",
            date: "2027-01-31",
            days: 7,
            amount: "199.9",
            currency: "EUR",
            toCurrency: "USD"
        ))
    }
    
    @Test func aListKeepsItsOrderAndLimitsWhenAskedAgain() throws {
        let usage = try Usage()
        let query = ShowQuery(kinds: [.subscription], sort: .largest, limit: 3, minAmount: MoneyValue(amount: 5, code: "USD"), maxAmount: MoneyValue(amount: 20, code: "USD"))
        let op = usage.run { factory().show(ShowCard(type: .payments, query: query, day: "2026-11-28")) }
        
        #expect(op == AssistantOp(kind: .show, type: "payments", kinds: [.subscription], minAmount: "5", maxAmount: "20", currency: "USD", sort: .largest, limit: 3))
    }
    
    // MARK: - Helpers
    
    private func factory() -> CardOpFactory {
        CardOpFactory(calendar: Fixture.calendar, now: Usage.now)
    }
    
    private func maps() -> ContextMaps {
        AssistantContext.maps(of: AssistantLists(calendar: Fixture.calendar, now: Usage.now))
    }
    
    private func card(_ type: ShowType, target: TargetRef? = nil) -> ShowCard {
        ShowCard(type: type, target: target, day: "2026-11-28")
    }
}
