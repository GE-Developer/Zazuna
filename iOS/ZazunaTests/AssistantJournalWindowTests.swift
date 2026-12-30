//
//  AssistantJournalWindowTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

struct AssistantJournalWindowTests {
    private var currency: CurrencySnapshot {
        CurrencySnapshot(baseCode: Usage.baseCode, rates: Fixture.rates)
    }
    
    private let today = Fixture.moment("2026-12-15", 15)
    private let calendar = Fixture.calendar
    
    @Test func searchesLoadFromTheStartOfTheirOwnWindow() {
        let days = AssistantOp(kind: .search, intent: .total, from: "2026-11-01", to: "2026-11-20")
        let compared = AssistantOp(kind: .search, intent: .compare, from: "2026-11-01", to: "2026-11-30")
        let explicit = AssistantOp(kind: .search, intent: .compare, from: "2026-11-01", to: "2026-11-30", compareFrom: "2025-11-01", compareTo: "2025-11-30")
        let ranking = AssistantOp(kind: .search, sort: .largest)
        
        #expect(need([days]) == .since("2026-11-01"))
        #expect(need([compared]) == .since("2026-10-01"))
        #expect(need([explicit]) == .since("2025-11-01"))
        #expect(need([ranking]) == .since(window(of: ranking)))
        #expect(need([ranking]) == .since("2006-12-15"))
    }
    
    @Test func aMonthAlsoLoadsTheMonthsItIsSetAgainst() {
        let november = AssistantOp(kind: .search, intent: .total, from: "2026-11-01", to: "2026-11-30")
        let biggest = AssistantOp(kind: .search, intent: .find, from: "2026-11-01", to: "2026-11-30", sort: .largest)
        
        #expect(need([AssistantOp(kind: .search)]) == .since("2026-09-01"))
        #expect(need([november]) == .since("2026-08-01"))
        #expect(need([biggest]) == .since("2026-11-01"))
    }
    
    @Test func sinceIncomeLooksThroughEveryIncome() {
        #expect(need([AssistantOp(kind: .search, span: .sinceIncome)]) == .all)
        #expect(need([AssistantOp(kind: .search, from: "2026-12-10", to: "2026-12-12", span: .sinceIncome)]) == .since("2026-12-10"))
    }
    
    @Test func draftsLoadOneDayBeforeTheirEarliestDay() {
        let records = [
            DraftFields(type: .income, title: "Bonus", amount: "100", date: "2026-12-12"),
            DraftFields(type: .spend, title: "Taxi", amount: "15", date: "2026-12-10"),
            DraftFields(type: .subscription, title: "Music", amount: "5", date: "2026-01-01")
        ]
        
        #expect(need([AssistantOp(kind: .add, records: records)]) == .since("2026-12-09"))
        #expect(need([AssistantOp(kind: .add, records: [DraftFields(title: "Taxi", amount: "15", date: "2027-01-01")])]) == .since("2026-12-14"))
        #expect(need([AssistantOp(kind: .add, records: [DraftFields(type: .newGoal, title: "Car")])]) == JournalNeed.none)
    }
    
    @Test func aCorrectionLooksForTheSavedRecordEverywhere() {
        #expect(need([AssistantOp(kind: .add, replace: true, records: [DraftFields(title: "Taxi", amount: "15")])]) == .all)
        #expect(need([AssistantOp(kind: .add, replace: true, records: [DraftFields(type: .debt, title: "Sam", amount: "15")])]) == .all)
    }
    
    @Test func whatCanBecomeAPlainRecordLooksForItsDouble() {
        let repayment = DraftFields(type: .repayment, amount: "50", date: "2026-12-12", direction: "lent")
        let paid = AssistantOp(kind: .act, type: "bill", action: .markPaid, date: "2026-12-10", amount: "80")
        
        #expect(need([AssistantOp(kind: .add, records: [repayment])]) == .since("2026-12-11"))
        #expect(need([paid]) == .since("2026-12-09"))
        #expect(need([AssistantOp(kind: .act, type: "bill", action: .markPaid, ref: 1)]) == JournalNeed.none)
    }
    
    @Test func selectorsLoadFromTheirDayOrEverything() {
        #expect(need([AssistantOp(kind: .delete, type: "spend", from: "2026-12-01")]) == .since("2026-12-01"))
        #expect(need([AssistantOp(kind: .edit, type: "income", date: "2026-12-14")]) == .since("2026-12-14"))
        #expect(need([AssistantOp(kind: .delete, type: "spend", words: ["taxi"])]) == .all)
        #expect(need([AssistantOp(kind: .act, type: "spend", action: .repeatToday, to: "2026-12-01")]) == .all)
        #expect(need([AssistantOp(kind: .delete, type: "spend", pick: .newest, from: "2026-12-14")]) == .all)
        #expect(need([AssistantOp(kind: .act, type: "regular_income", action: .receive, ref: 1)]) == .all)
        #expect(need([AssistantOp(kind: .act, type: "subscription", action: .pause, ref: 1)]) == JournalNeed.none)
    }
    
    @Test func wholeHistoryReadsLoadEverythingAndTheRestNothing() {
        #expect(need([AssistantOp(kind: .review, month: "2026-11")]) == .all)
        #expect(need([AssistantOp(kind: .show, type: "plans")]) == .all)
        #expect(need([AssistantOp(kind: .show, type: "expected")]) == .all)
        #expect(need([AssistantOp(kind: .show, type: "upcoming")]) == .all)
        #expect(need([AssistantOp(kind: .show, type: "outlook")]) == .all)
        #expect(need([AssistantOp(kind: .show, type: "goals", span: .sinceIncome)]) == .all)
        #expect(need([AssistantOp(kind: .show, type: "goals", span: .all)]) == JournalNeed.none)
        #expect(need([AssistantOp(kind: .show, type: "payments")]) == JournalNeed.none)
        #expect(need([AssistantOp(kind: .show, type: "signals")]) == .since("2026-09-16"))
        #expect(need([AssistantOp(kind: .open, screen: .account)]) == JournalNeed.none)
        #expect(need([AssistantOp(kind: .edit, type: "settings", setting: .theme, value: "dark")]) == JournalNeed.none)
        #expect(need([]) == JournalNeed.none)
    }
    
    @Test func aPlanTakesTheWidestNeed() {
        let search = AssistantOp(kind: .search, from: "2026-11-01", to: "2026-11-20")
        let add = AssistantOp(kind: .add, records: [DraftFields(title: "Taxi", amount: "15")])
        
        #expect(need([add, search]) == .since("2026-11-01"))
        #expect(need([search, AssistantOp(kind: .review, month: "2026-10")]) == .all)
    }
    
    @Test func aSearchOverTheLoadedWindowEqualsTheWholeJournal() throws {
        let food = PaymentCategory(kind: .spending, sortOrder: 0)
        let spends = (0..<40).map { index in
            Spend(
                amount: Decimal(10 + index),
                currencyCode: index.isMultiple(of: 3) ? "USD" : Usage.baseCode,
                day: calendar.date(byAdding: .day, value: -index * 19, to: Fixture.day("2026-12-15")) ?? today,
                categoryID: index.isMultiple(of: 2) ? food.id : nil,
                note: index.isMultiple(of: 4) ? "Taxi" : "Cafe",
                createdAt: today
            )
        }
        let incomes = (0..<10).map { Fixture.record(.income, Decimal(1_000 + $0), on: calendar.dayString(from: calendar.date(byAdding: .month, value: -$0 * 2, to: today) ?? today)) }
        let payments = [Fixture.payment(name: "Netflix", first: "2024-01-05")]
        let maps = ContextMaps(categories: [1: food.id])
        let ops = [
            AssistantOp(kind: .search, intent: .compare, categories: [1], from: "2026-09-01", to: "2026-11-30"),
            AssistantOp(kind: .search, intent: .total, words: ["taxi"]),
            AssistantOp(kind: .search, intent: .find, from: "2026-06-10", to: "2026-07-20", group: .day)
        ]
        
        for op in ops {
            guard case .since(let day) = need([op], maps: maps) else { Issue.record("no window"); continue }
            let query = SearchTool.query(of: op, maps: maps, today: today, calendar: calendar)
            let engine = SearchEngine(calendar: calendar, today: today)
            let whole = SearchData(spends: spends, incomes: incomes, payments: payments, categories: [food], currency: currency)
            let start = try #require(calendar.date(fromDay: day))
            let loaded = SearchData(spends: spends.filter { $0.day >= start }, incomes: incomes.filter { $0.day >= start }, payments: payments, categories: [food], currency: currency)
            
            #expect(engine.run(query, data: loaded) == engine.run(query, data: whole))
        }
    }
    
    // MARK: - Helpers
    
    private func need(_ ops: [AssistantOp], maps: ContextMaps = ContextMaps()) -> JournalNeed {
        AssistantJournalWindow.need(for: ops, maps: maps, today: today, calendar: calendar)
    }
    
    private func window(of op: AssistantOp) -> String {
        let query = SearchTool.query(of: op, maps: ContextMaps(), today: today, calendar: calendar)
        return calendar.dayString(from: SearchEngine(calendar: calendar, today: today).window(of: query).start)
    }
}
