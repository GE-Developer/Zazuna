//
//  TrendsHistoryTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
@Suite(.timeLimit(.minutes(5)))
struct TrendsHistoryTests {
    @Test func monthsAreNilUntilTheFirstLoad() async throws {
        let usage = try Usage()
        let empty = try Usage()
        _ = try usage.spend(300, on: "2026-11-03")
        let history = usage.run { TrendsHistory() }
        let emptyHistory = empty.run { TrendsHistory() }
        
        #expect(history.months == nil)
        #expect(history.baseCode == nil)
        #expect(history.version == 0)
        
        await history.load(today: Usage.today)
        await emptyHistory.load(today: Usage.today)
        
        #expect(history.months?.isEmpty == false)
        #expect(history.baseCode == Usage.baseCode)
        #expect(history.version == 1)
        #expect(emptyHistory.months?.isEmpty == true)
    }
    
    @Test func loadEqualsTheCalculators() async throws {
        let usage = try Usage()
        let trip = Goal(name: "Отпуск", currencyCode: "RUB", target: 120_000)
        try usage.goals.save(trip)
        _ = try usage.payment("Аренда", 30_000, kind: .expense, first: "2026-01-03")
        _ = try usage.spend(1_500, on: "2026-10-12")
        _ = try usage.spend(20, on: "2026-11-02", code: "USD")
        let bonus = try usage.spend(100_000, on: "2026-11-02", kind: .income)
        try usage.goalService.save(income: bonus, shares: [GoalShare(goalID: trip.id, amount: 30_000)])
        let history = usage.run { TrendsHistory() }
        
        await history.load(today: Usage.today)
        
        let setAside = GoalCalculator(calendar: Fixture.calendar).setAside(
            usage.moves.allMoves,
            incomes: Dictionary(uniqueKeysWithValues: usage.incomes.allSpends().map { ($0.id, $0) }),
            baseCode: Usage.baseCode,
            convert: Usage.toBase
        )
        let expected = usage.history().map { month in
            var month = month
            month.setAside = setAside[month.start] ?? 0
            return month
        }
        
        #expect(history.months == expected)
        #expect(expected.map(\.setAside).contains(30_000))
    }
    
    @Test func keyChangesAfterAPaymentEditAPremiumChangeAndASpend() throws {
        let usage = try Usage()
        var netflix = try usage.payment("Netflix", 799, first: "2026-01-05")
        let history = usage.run { TrendsHistory() }
        let start = history.key
        
        netflix.amount = 899
        try usage.payments.save(netflix)
        let edited = history.key
        usage.purchases.testTier = .premium
        let premium = history.key
        _ = try usage.spend(300, on: "2026-11-03")
        
        #expect(edited != start)
        #expect(premium != edited)
        #expect(history.key != premium)
    }
    
    @Test func versionGrowsOnEveryLoadAndAnEqualKeyIsSkipped() async throws {
        let usage = try Usage()
        _ = try usage.spend(300, on: "2026-11-03")
        let history = usage.run { TrendsHistory() }
        
        await history.load(today: Usage.today)
        await history.load(today: Usage.today)
        
        #expect(history.version == 1)
        
        _ = try usage.spend(500, on: "2026-11-04")
        await history.load(today: Usage.today)
        
        #expect(history.version == 2)
        #expect(history.months?.last?.outgoing.amount == 800)
        
        await history.load(today: Fixture.day("2026-11-29"))
        
        #expect(history.version == 3)
    }
    
    @Test func historyKeepsTheBaseCodeItWasComputedIn() async throws {
        let usage = try Usage()
        _ = try usage.spend(900, on: "2026-11-03")
        let history = usage.run { TrendsHistory() }
        
        await history.load(today: Usage.today)
        usage.currency.baseCode = "USD"
        
        #expect(history.baseCode == "RUB")
        #expect(history.months?.last?.outgoing.amount == 900)
        
        await history.load(today: Usage.today)
        
        #expect(history.baseCode == "USD")
        #expect(history.months?.last?.outgoing.amount == 10)
    }
}
