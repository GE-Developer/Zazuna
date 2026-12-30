//
//  SuggestionFactoryTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
struct SuggestionFactoryTests {
    // MARK: - Starters
    
    @Test func aMonthStarterSearchesItsMonthUpToToday() throws {
        let usage = try Usage()
        let cafe = try category(.spending, in: usage)
        let october = Fixture.day("2026-10-15")
        
        try usage.run {
            let current = try #require(factory().op(for: .categoryThisMonth(cafe.id)))
            let focused = try #require(factory().op(for: .context(AssistantEntry(month: october, categoryID: cafe.id, side: .outflow))))
            let incomes = try #require(factory().op(for: .context(AssistantEntry(month: october, categoryID: nil, side: .income))))
            let outflow = try #require(factory().op(for: .context(AssistantEntry(month: nil, categoryID: nil, side: .outflow))))
            
            #expect([current.from, current.to] == ["2026-11-01", "2026-11-28"])
            #expect([focused, incomes].allSatisfy { [$0.from, $0.to] == ["2026-10-01", "2026-10-31"] })
            #expect([outflow.from, outflow.to] == ["2026-11-01", "2026-11-28"])
            #expect([current, focused, incomes, outflow].map(\.kinds) == [[.spending], [.spending], [.income], []])
            #expect([current, focused, incomes, outflow].map { categories(of: $0) } == [[cafe.id], [cafe.id], [], []])
            #expect([current, focused, incomes, outflow].map(\.group) == [.none, .none, .category, .category])
        }
    }
    
    @Test func listStartersOpenListsAndTextStartersHaveNoOperation() throws {
        let usage = try Usage()
        
        usage.run {
            #expect(factory().op(for: .due)?.type == ShowType.upcoming.rawValue)
            #expect(factory().op(for: .debts)?.type == ShowType.debts.rawValue)
            #expect(factory().op(for: .goals)?.type == ShowType.goals.rawValue)
            #expect(factory().op(for: .assets) == nil)
            #expect(factory().op(for: .review(month: "2026-10")) == nil)
            #expect(factory().op(for: .example(.lunch)) == nil)
            #expect(factory().op(for: .categoryThisMonth(UUID())) == nil)
        }
    }
    
    @Test func startersAreNamedAfterTheirRecordAndMonth() throws {
        let usage = try Usage()
        let cafe = try category(.spending, in: usage)
        let october = Fixture.day("2026-10-15")
        let specs: [StarterSpec] = [
            .context(AssistantEntry(month: october, categoryID: cafe.id, side: .outflow)),
            .context(AssistantEntry(month: october, categoryID: nil, side: .income)),
            .categoryThisMonth(cafe.id),
            .review(month: "2026-10")
        ]
        
        usage.run {
            let items = factory().starters(for: specs)
            
            #expect(items.map(\.id) == [0, 1, 2, 3])
            #expect(items.map(\.spec) == specs)
            #expect(items.map(\.title) == [
                String(format: L10n("Assistant.starter.category"), cafe.title, month("2026-10")),
                String(format: L10n("Assistant.starter.category"), CashflowSide.income.title, month("2026-10")),
                String(format: L10n("Assistant.starter.category"), cafe.title, L10n("Chat.period.thisMonth")),
                String(format: L10n("Assistant.starter.review"), month("2026-10"))
            ])
        }
    }
    
    // MARK: - Follow-ups
    
    @Test func aSearchKeepsItsOwnDatesAndChangesOnlyTheGrouping() throws {
        let usage = try Usage()
        let query = SearchQuery(words: ["кофе"], minAmount: 100, preset: .thisMonth)
        
        let ops = usage.run { followUps(after: [question(), search(query, day: "2026-10-15")]) }.compactMap(\.op)
        
        #expect(ops.map(\.group) == [.category, .month, .place])
        #expect(ops.allSatisfy { [$0.from, $0.to, $0.minAmount] == ["2026-10-01", "2026-10-15", "100"] && $0.words == ["кофе"] })
    }
    
    @Test func thePreviousPeriodIsAsLongAsTheShownOne() throws {
        let usage = try Usage()
        let days = SearchQuery(from: "2026-11-10", to: "2026-11-16", group: .category)
        let month = SearchQuery(group: .category, preset: .thisMonth)
        
        let items = usage.run { [days, month].map { followUps(after: [search($0, day: "2026-11-28")]).last } }
        
        #expect(items.map { $0?.title } == [L10n("Assistant.previous"), L10n("Assistant.previous")])
        #expect(items.map { [$0?.op?.from, $0?.op?.to] } == [["2026-11-03", "2026-11-09"], ["2026-10-01", "2026-10-28"]])
        #expect(items.allSatisfy { $0?.op?.group == .category })
    }
    
    @Test func groupingARankingReadsTheWholePeriodAgain() throws {
        let usage = try Usage()
        let query = SearchQuery(sort: .largest, limit: 1, skip: 1, preset: .allTime)
        
        let ops = usage.run { followUps(after: [question(), search(query, day: "2026-11-28")]) }.compactMap(\.op)
        
        #expect(ops.map(\.group) == [.category, .month, .place])
        #expect(ops.allSatisfy { $0.sort == nil && $0.limit == 0 && $0.skip == 0 })
    }
    
    @Test func allTimeHasNoPeriodBefore() throws {
        let usage = try Usage()
        let query = SearchQuery(group: .category, preset: .allTime)
        
        let items = usage.run { followUps(after: [search(query, day: "2026-11-28")]) }
        
        #expect(items.compactMap { $0.op?.group } == [.month, .place])
    }
    
    @Test func nothingFoundOffersWiderPeriodsOfTheSameSearch() throws {
        let usage = try Usage()
        let query = SearchQuery(words: ["пицца"], preset: .thisMonth)
        
        let items = usage.run { followUps(after: [search(query, day: "2026-11-28", count: 0)]) }
        
        #expect(items.map(\.title) == [L10n("Chat.period.threeMonths"), L10n("Chat.period.allTime")])
        #expect(items.map { [$0.op?.from, $0.op?.to] } == [["2026-09-01", "2026-11-28"], ["2006-11-28", "2026-11-28"]])
        #expect(items.allSatisfy { $0.op?.words == ["пицца"] })
    }
    
    @Test func aReviewOffersTheMonthBefore() throws {
        let usage = try Usage()
        let cafe = try category(.spending, in: usage)
        let months = [ReviewMonth(start: "2026-10", outgoing: 500, amounts: [ReviewAmount(kind: .spending, categoryID: cafe.id, amount: 500)])]
        let review = message(.review(ReviewCard(month: "2026-10", day: "2026-11-28", baseCode: Usage.baseCode, months: months)))
        
        usage.run {
            let items = followUps(after: [question(), review])
            
            #expect(items.map(\.title) == [String(format: L10n("Assistant.starter.review"), month("2026-09"))])
            #expect(items.first?.op == nil)
        }
    }
    
    @Test func aChipOfADeletedRecordIsNotOffered() throws {
        let usage = try Usage()
        let query = SearchQuery(intent: .compare, paymentIDs: [UUID()], preset: .thisMonth)
        
        let items = usage.run { followUps(after: [search(query, day: "2026-11-28")]) }
        
        #expect(items == [FollowUpItem(id: 0, title: L10n("Assistant.why"), op: nil)])
    }
    
    @Test func chipsBelongToTheLastCardOfTheLastQuestion() throws {
        let usage = try Usage()
        let search = search(SearchQuery(), day: "2026-11-28")
        let show = message(.show(ShowCard(type: .payments, day: "2026-11-28")))
        let words = message(.answer(AssistantAnswer(text: "Всё хорошо", points: [], values: [:], describes: [show.id])))
        let reply = message(.reply(AssistantReplyLine(code: .partial)))
        
        usage.run {
            #expect(followUps(after: [question(), search, show]) == [FollowUpItem(id: 0, title: L10n("Assistant.explain"), op: nil)])
            #expect(followUps(after: [question(), search, show, words]).isEmpty)
            #expect(followUps(after: [question(), show, question()]).isEmpty)
            #expect(followUps(after: [question(), show, question(), reply]).isEmpty)
            #expect(followUps(after: []).isEmpty)
        }
    }
    
    // MARK: - Helpers
    
    private func factory() -> SuggestionFactory {
        SuggestionFactory(locale: LanguageManager.shared.locale, calendar: Fixture.calendar, today: Usage.now) {
            CardOpFactory(calendar: Fixture.calendar, now: Usage.now)
        }
    }
    
    private func followUps(after messages: [AssistantMessage]) -> [FollowUpItem] {
        factory().followUps(in: messages)
    }
    
    private func message(_ payload: AssistantPayload) -> AssistantMessage {
        AssistantMessage(id: UUID(), chatID: UUID(), order: 0, createdAt: Usage.now, payload: payload)
    }
    
    private func question() -> AssistantMessage {
        message(.question(AssistantQuestion(text: "Сколько на кафе?")))
    }
    
    private func search(_ query: SearchQuery, day: String, count: Int = 3) -> AssistantMessage {
        message(.search(SearchCard(query: query, day: day, baseCode: Usage.baseCode, count: count)))
    }
    
    private func category(_ kind: CategoryKind, in usage: Usage) throws -> PaymentCategory {
        try #require(usage.categories.categories.last { $0.kind == kind })
    }
    
    private func categories(of op: AssistantOp) -> [UUID?] {
        let maps = AssistantContext.maps(of: AssistantLists(calendar: Fixture.calendar, now: Usage.now))
        return op.categories.map { maps.categories[$0] }
    }
    
    private func month(_ month: String) -> String {
        FactFormatter(locale: LanguageManager.shared.locale, calendar: Fixture.calendar).string(.month(month))
    }
}
