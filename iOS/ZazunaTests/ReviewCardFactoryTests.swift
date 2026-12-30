//
//  ReviewCardFactoryTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
struct ReviewCardFactoryTests {
    @Test func anEmptyMonthOffersTheNearestOnesBeforeTheCurrent() throws {
        let usage = try Usage()
        _ = try usage.spend(350, on: "2026-03-05")
        _ = try usage.spend(350, on: "2026-04-10")
        _ = try usage.spend(5_000, on: "2026-08-20", kind: .income)
        _ = try usage.spend(350, on: "2026-11-10")
        _ = try usage.payment("Netflix", 799, first: "2026-10-05")
        
        #expect(questions(in: "2026-06", of: usage) == questions(about: ["2026-04", "2026-08"]))
        #expect(questions(in: "2026-09", of: usage) == questions(about: ["2026-08", "2026-10"]))
        #expect(questions(in: "2026-10", of: usage) == questions(about: ["2026-08"]))
        #expect(questions(in: "2026-02", of: usage) == questions(about: ["2026-03"]))
    }
    
    @Test func aReviewShowsItsCategoriesFiguresAndMissingRates() throws {
        let usage = try Usage()
        let categories = usage.categories.categories.filter { $0.kind == .spending }.prefix(4)
        let amounts = zip(categories, [Decimal(100), 400, 300, 200]).map { ReviewAmount(kind: .spending, categoryID: $0.id, amount: $1) }
        let bill = ReviewAmount(kind: .expense, categoryID: nil, amount: 50)
        let september = ReviewMonth(start: "2026-09", outgoing: 100, excludedCount: 5, amounts: [bill])
        let october = ReviewMonth(start: "2026-10", income: 3_000, outgoing: 1_050, excludedCount: 2, amounts: amounts + [bill])
        let november = ReviewMonth(start: "2026-11", outgoing: 100, amounts: Array(amounts.prefix(1)))
        
        let item = item(for: card("2026-10", day: "2026-11-03", months: [september, october, november]), in: usage)
        let simple = self.item(for: card("2026-11", day: "2026-11-28", months: [october, november]), in: usage)
        
        let shares = try #require(item.categories)
        let excluded = try #require(CostSummary.excludedText(count: 2))
        
        #expect(shares.rows.map(\.category?.id) == [1, 2, 3, 0].map { categories[$0].id } + [nil])
        #expect(shares.rows.map(\.amount) == [400, 300, 200, 100, 50].map { money($0) })
        #expect(shares.shares.map(\.amount) == [400, 300, 200, 150])
        #expect(shares.rows.last?.title == PaymentCategory.noCategoryTitle)
        #expect(shares.rows.map { $0.route == nil } == [false, false, false, false, true])
        #expect(item.total == money(1_050))
        #expect(item.figures.map(\.title) == [L10n("Income.title")])
        #expect(item.figures.map(\.amount) == [money(3_000)])
        #expect(item.notes.last == excluded)
        #expect(item.emptyText == nil && item.months.isEmpty)
        #expect(item.ageText != nil)
        #expect(!simple.notes.contains(excluded))
        #expect(simple.categories?.rows.count == 1)
        #expect(simple.figures.isEmpty)
        #expect(simple.ageText == nil)
    }
    
    @Test func aCategoryRowOpensItsMonth() throws {
        let usage = try Usage()
        let category = try #require(usage.categories.categories.first { $0.kind == .expense })
        let month = ReviewMonth(start: "2026-02", outgoing: 300, amounts: [
            ReviewAmount(kind: .expense, categoryID: category.id, amount: 200),
            ReviewAmount(kind: .expense, categoryID: UUID(), amount: 60),
            ReviewAmount(kind: .expense, categoryID: nil, amount: 40),
            ReviewAmount(kind: .income, categoryID: nil, amount: 900)
        ])
        
        let item = item(for: card("2026-02", months: [month]), in: usage)
        let rows = item.categories?.rows ?? []
        
        #expect(rows.map(\.amount) == [200, 100].map { money($0) })
        #expect(rows.first?.route == RecordsRoute(title: category.title, period: item.period.title, query: SearchQuery(
            kinds: [.expense],
            categoryIDs: [category.id],
            from: "2026-02-01",
            to: "2026-02-28"
        )))
        #expect(rows.last?.route == nil)
    }
    
    @Test func theComparisonNamesTheOnlyMonthOrTheUsualOne() throws {
        let usage = try Usage()
        let months = [("2026-08", 100), ("2026-09", 300), ("2026-10", 500), ("2026-11", 500)].map { ReviewMonth(start: $0.0, outgoing: Decimal($0.1)) }
        let october = FactFormatter(locale: LanguageManager.shared.locale, calendar: Fixture.calendar).string(.month("2026-10"))
        let less = ReviewMonth(start: "2026-11", outgoing: Decimal(string: "149.6")!)
        
        func notes(_ month: String, _ months: [ReviewMonth]) -> [String] {
            item(for: card(month, months: months), in: usage).notes
        }
        
        #expect(notes("2026-08", months) == [])
        #expect(notes("2026-11", months) == [String(format: L10n("Chat.usual.more"), money(200).full)])
        #expect(notes("2026-11", Array(months.prefix(3)) + [less]) == [String(format: L10n("Chat.usual.less"), money(150).full)])
        #expect(notes("2026-10", [months[0], months[1], ReviewMonth(start: "2026-10", outgoing: 200)]) == [L10n("Chat.usual.same")])
        #expect(notes("2026-11", [months[2], less]) == [String(format: L10n("Chat.compare.less"), money(350).full, october)])
        #expect(notes("2026-11", [months[2], months[3]]) == [])
    }
    
    // MARK: - Helpers
    
    private func card(_ month: String, day: String = "2026-11-28", months: [ReviewMonth] = []) -> ReviewCard {
        ReviewCard(month: month, day: day, baseCode: Usage.baseCode, months: months)
    }
    
    private func money(_ amount: Decimal) -> MoneyStrings {
        CashflowFormatter(calendar: Fixture.calendar, locale: LanguageManager.shared.locale).plain(amount, code: Usage.baseCode)
    }
    
    private func item(for card: ReviewCard, in usage: Usage) -> ReviewCardItem {
        usage.run {
            let locale = LanguageManager.shared.locale
            let ages = CardAgeFormatter(locale: locale, calendar: Fixture.calendar, now: Usage.now)
            return ReviewCardFactory(locale: locale, calendar: Fixture.calendar, now: Usage.now, ages: ages).item(for: card, id: UUID())
        }
    }
    
    private func questions(in month: String, of usage: Usage) -> [String] {
        item(for: card(month), in: usage).months.map(\.question)
    }
    
    private func questions(about months: [String]) -> [String] {
        let formatter = FactFormatter(locale: LanguageManager.shared.locale, calendar: Fixture.calendar)
        return months.map { String(format: L10n("Assistant.starter.review"), formatter.string(.month($0))) }
    }
}
