//
//  RecordsTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
@Suite(.timeLimit(.minutes(5)))
struct RecordsTests {
    // MARK: - Routes
    
    @Test func theRecordsOfAReportRowAddUpToItsAmount() async throws {
        let usage = try Usage()
        let (food, housing) = try filled(usage)
        let item = try await review("2026-10", in: usage)
        let rows = item.categories?.rows ?? []
        
        #expect(Set(rows.compactMap(\.category?.id)) == [food.id, housing.id])
        for row in rows {
            let vm = await opened(try #require(row.route), in: usage)
            
            #expect(vm.total == trimmed(row.category?.id == food.id ? 400 : 30_000))
            #expect(vm.period == item.period.title)
            #expect(vm.title == row.title)
            #expect(!vm.isEmpty)
        }
    }
    
    @Test func monthAndDayGroupsOpenExactlyTheirRecords() async throws {
        let usage = try Usage()
        _ = try filled(usage)
        
        let months = try await answer(SearchQuery(kinds: [.spending], from: "2026-09-01", to: "2026-10-31", group: .month), in: usage)
        let days = try await answer(SearchQuery(kinds: [.spending], from: "2026-10-01", to: "2026-10-31", group: .day), in: usage)
        
        #expect(months.groups.count == 2)
        #expect(days.groups.count == 2)
        for group in months.groups + days.groups {
            let vm = await opened(try #require(group.route), in: usage)
            #expect(vm.total == group.amount)
        }
    }
    
    @Test func allRecordsOpenTheWholeAnswer() async throws {
        let usage = try Usage()
        _ = try filled(usage)
        let answer = try await answer(SearchQuery(kinds: [.spending], from: "2026-09-01", to: "2026-10-31", group: .category), in: usage)
        
        let vm = await opened(try #require(answer.all?.route), in: usage)
        
        #expect(vm.refs.count == 3)
        #expect(vm.total == answer.total)
        #expect(vm.title == answer.title)
        #expect(vm.period == answer.period.title)
    }
    
    // MARK: - List
    
    @Test func aDeletedRecordDisappearsAfterAReload() async throws {
        let usage = try Usage()
        _ = try usage.spend(100, on: "2026-11-10")
        let extra = try usage.spend(50, on: "2026-11-12")
        let vm = await opened(route(SearchQuery(from: "2026-11-01", to: "2026-11-28")), in: usage)
        let key = vm.loadKey
        
        #expect(vm.refs.count == 2)
        #expect(vm.total == trimmed(150))
        
        try usage.spends.delete(extra)
        #expect(vm.loadKey != key)
        await usage.run { await vm.load() }
        
        #expect(vm.refs.count == 1)
        #expect(vm.total == trimmed(100))
    }
    
    @Test func anEmptyListSaysSoOnlyAfterLoading() async throws {
        let usage = try Usage()
        let vm = model(route(SearchQuery(from: "2026-11-01", to: "2026-11-28")), in: usage)
        
        #expect(!vm.isEmpty)
        #expect(vm.total == nil)
        
        await usage.run { await vm.load() }
        
        #expect(vm.isEmpty)
        #expect(vm.emptyTitle == L10n("Chat.nothingFound"))
    }
    
    @Test func aRowOpensItsRecordAndAChargeItsPayment() async throws {
        let usage = try Usage()
        let coffee = try usage.spend(100, on: "2026-11-10")
        let netflix = try usage.payment("Netflix", 799, first: "2026-11-05")
        let vm = await opened(route(SearchQuery(from: "2026-11-01", to: "2026-11-28")), in: usage)
        
        #expect(vm.refs == [.spend(coffee.id), .charge(payment: netflix.id, day: "2026-11-05")])
        
        usage.run { vm.refs.forEach { vm.open($0) } }
        
        #expect(vm.spends.spendToShow?.id == coffee.id)
        #expect(vm.payments.paymentToShow?.id == netflix.id)
    }
    
    // MARK: - Helpers
    
    private func filled(_ usage: Usage) throws -> (food: PaymentCategory, housing: PaymentCategory) {
        let food = try #require(usage.categories.categories.first { $0.kind == .spending })
        let housing = try #require(usage.categories.categories.first { $0.kind == .expense })
        
        for (amount, day) in [(Decimal(150), "2026-10-03"), (250, "2026-10-20"), (70, "2026-09-08")] {
            try usage.spends.save(Fixture.record(.spending, amount, on: day, categoryID: food.id))
        }
        var rent = Fixture.payment(name: "Аренда", kind: .expense, amount: 30_000, first: "2026-10-01")
        rent.categoryID = housing.id
        try usage.payments.save(rent)
        return (food, housing)
    }
    
    private func snapshot(of usage: Usage) async throws -> AssistantSnapshot {
        let source = usage.run { AssistantSnapshotSource { .light } }
        return try await usage.run { try await source.make(journals: .since("2026-01-01"), chatDrafts: [], now: Usage.now) }
    }
    
    private func review(_ month: String, in usage: Usage) async throws -> ReviewCardItem {
        let builder = ReviewBuilder(snapshot: try await snapshot(of: usage))
        let card = builder.card(of: Fixture.day(month + "-01"), history: builder.months())
        
        return usage.run {
            let locale = LanguageManager.shared.locale
            let ages = CardAgeFormatter(locale: locale, calendar: Fixture.calendar, now: Usage.now)
            return ReviewCardFactory(locale: locale, calendar: Fixture.calendar, now: Usage.now, ages: ages).item(for: card, id: UUID())
        }
    }
    
    private func answer(_ query: SearchQuery, in usage: Usage) async throws -> AnswerCardItem {
        let output = SearchTool().run(query, snapshot: try await snapshot(of: usage))
        let card = try #require(output.cards.compactMap { if case .search(let card) = $0 { card } else { nil } }.first)
        
        return usage.run {
            let locale = LanguageManager.shared.locale
            let factory = AnswerCardFactory(
                locale: locale,
                calendar: Fixture.calendar,
                now: Usage.now,
                rows: usage.cardRows(),
                ops: CardOpFactory(calendar: Fixture.calendar, now: Usage.now),
                ages: CardAgeFormatter(locale: locale, calendar: Fixture.calendar, now: Usage.now)
            )
            return factory.item(for: card, id: UUID())
        }
    }
    
    private func route(_ query: SearchQuery) -> RecordsRoute {
        RecordsRoute(title: "", period: "", query: query)
    }
    
    private func model(_ route: RecordsRoute, in usage: Usage) -> RecordsViewModel {
        usage.run { RecordsViewModel(route: route, manager: AssistantManager(source: AssistantSnapshotSource { .light })) }
    }
    
    private func opened(_ route: RecordsRoute, in usage: Usage) async -> RecordsViewModel {
        let vm = model(route, in: usage)
        await usage.run { await vm.load() }
        return vm
    }
    
    private func trimmed(_ amount: Decimal) -> MoneyStrings {
        MoneyFormatter(locale: LanguageManager.shared.locale).trimmedStrings(amount, code: Usage.baseCode)
    }
}
