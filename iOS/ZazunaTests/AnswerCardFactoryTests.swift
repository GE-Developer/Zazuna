//
//  AnswerCardFactoryTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
struct AnswerCardFactoryTests {
    // MARK: - Periods
    
    @Test func periodChipsCountFromTodayAndTheCardsOwnOneIsSelected() throws {
        let usage = try Usage()
        let month = SearchQuery(preset: .thisMonth)
        let november = SearchQuery(from: "2026-11-01", to: "2026-11-30")
        let december = Fixture.moment("2026-12-10", 15)
        
        let fresh = item(for: card(month), in: usage)
        let old = item(for: card(month), in: usage, at: december)
        let whole = item(for: card(november), in: usage, at: december)
        
        #expect(fresh.period.presets.map { [$0.op.from, $0.op.to] } == [
            ["2026-11-01", "2026-11-28"], ["2026-10-01", "2026-10-31"], ["2026-09-01", "2026-11-28"],
            ["2026-01-01", "2026-11-28"], ["2006-11-28", "2026-11-28"]
        ])
        #expect(fresh.period.presets.map(\.isSelected) == [true, false, false, false, false])
        #expect(old.period.presets.allSatisfy { !$0.isSelected })
        #expect(whole.period.presets.map(\.isSelected) == [false, true, false, false, false])
    }
    
    @Test func onlyAnOldCardOffersFreshNumbersForItsWholeMonth() throws {
        let usage = try Usage()
        let card = card(SearchQuery(words: ["кофе"], preset: .thisMonth))
        
        #expect(item(for: card, in: usage).refresh == nil)
        
        let op = try #require(item(for: card, in: usage, at: Fixture.moment("2026-12-10", 15)).refresh?.op)
        
        #expect([op.from, op.to] == ["2026-11-01", "2026-11-30"])
        #expect(op.words == ["кофе"])
    }
    
    @Test func freshNumbersCompareAsManyDaysAsBefore() throws {
        let usage = try Usage()
        let query = SearchQuery(from: "2026-11-01", to: "2026-11-28", compareFrom: "2026-10-01", compareTo: "2026-10-28")
        
        let op = try #require(item(for: card(query), in: usage, at: Fixture.moment("2026-12-10", 15)).refresh?.op)
        
        #expect([op.from, op.to] == ["2026-11-01", "2026-11-30"])
        #expect([op.compareFrom, op.compareTo] == ["2026-10-01", "2026-10-30"])
    }
    
    @Test func freshNumbersOfAPeriodThatWouldReachItsComparisonTakeTheOneBefore() throws {
        let usage = try Usage()
        let query = SearchQuery(intent: .compare, from: "2026-11-23", to: "2026-11-28", compareFrom: "2026-11-16", compareTo: "2026-11-21")
        
        let near = try #require(item(for: card(query), in: usage, at: Fixture.moment("2026-11-29", 15)).refresh?.op)
        let far = try #require(item(for: card(query), in: usage, at: Fixture.moment("2026-12-10", 15)).refresh?.op)
        
        #expect([near.from, near.to, near.compareFrom, near.compareTo] == ["2026-11-23", "2026-11-29", "2026-11-16", "2026-11-22"])
        #expect([far.from, far.to, far.compareFrom, far.compareTo] == ["2026-11-23", "2026-12-10", "", ""])
    }
    
    // MARK: - Filters
    
    @Test func eachFilterChipRemovesOnlyItself() throws {
        let usage = try Usage()
        let netflix = try usage.payment("Netflix", 799, first: "2026-10-05")
        let category = try #require(usage.categories.categories.first { $0.kind == .subscription })
        let query = SearchQuery(
            kinds: [.subscription],
            categoryIDs: [category.id],
            paymentIDs: [netflix.id],
            words: ["кофе"],
            minAmount: 100,
            maxAmount: 500,
            preset: .thisMonth
        )
        
        let ops = item(for: card(query), in: usage).filters.map(\.op)
        let kept = ops.map { [!$0.kinds.isEmpty, !$0.categories.isEmpty, !$0.payments.isEmpty, !$0.words.isEmpty, !$0.minAmount.isEmpty, !$0.maxAmount.isEmpty] }
        
        #expect(kept == (0..<6).map { removed in (0..<6).map { $0 != removed } })
    }
    
    @Test func anExceptChipIsMarkedAndTheLastOneTurnsItOff() throws {
        let usage = try Usage()
        let category = try #require(usage.categories.categories.first { $0.kind == .spending })
        let query = SearchQuery(categoryIDs: [category.id], words: ["кофе"], except: true, preset: .thisMonth)
        var alone = query
        alone.words = []
        
        let both = item(for: card(query), in: usage).filters
        let last = item(for: card(alone), in: usage).filters
        
        let names = [category.title, String(format: L10n("Chat.filter.word"), "кофе")]
        
        #expect(both.map(\.title) == names.map { String(format: L10n("Assistant.except"), $0) })
        #expect(both.map(\.label) == names.map { String(format: L10n("Chat.filter.remove"), $0) })
        #expect(both.map(\.op.except) == [true, true])
        #expect(last.map(\.op.except) == [false])
    }
    
    @Test func limitsKeepTheirCurrencyUntilTheLastOneGoes() throws {
        let usage = try Usage()
        let query = SearchQuery(minAmount: 10, maxAmount: 50, currency: "USD", preset: .thisMonth)
        var alone = query
        alone.maxAmount = nil
        let money = MoneyFormatter(locale: LanguageManager.shared.locale)
        
        let both = item(for: card(query), in: usage).filters
        let last = item(for: card(alone), in: usage).filters
        
        #expect(both.map(\.title) == [
            String(format: L10n("Assistant.atLeast"), money.trimmedStrings(10, code: "USD").full),
            String(format: L10n("Assistant.upTo"), money.trimmedStrings(50, code: "USD").full)
        ])
        #expect(both.map(\.op.currency) == ["USD", "USD"])
        #expect(last.map(\.op.currency) == [""])
    }
    
    @Test func aLockedPaymentIsNotCalledDeleted() throws {
        let usage = try Usage()
        let payments = try (0..<3).map { try usage.payment("Платёж \($0)", 100, first: "2026-10-05", minutesAgo: Double(10 - $0)) }
        let locked = SearchQuery(paymentIDs: [payments[0].id, payments[2].id], preset: .thisMonth)
        let gone = SearchQuery(paymentIDs: [payments[0].id, UUID()], preset: .thisMonth)
        
        #expect(usage.payments.lockedPayments.map(\.id) == [payments[2].id])
        #expect(item(for: card(locked), in: usage).filters.map(\.title) == [LockedKind.payments.rowTitle])
        #expect(item(for: card(gone), in: usage).filters.map(\.title) == [L10n("Assistant.deleted")])
    }
    
    @Test func aDeletedPaymentLeavesOnlyTheChipThatRemovesIt() throws {
        let usage = try Usage()
        let query = SearchQuery(paymentIDs: [UUID()], words: ["кофе"], preset: .thisMonth)
        
        let item = item(for: card(query), in: usage, at: Fixture.moment("2026-12-10", 15))
        
        #expect(item.period.presets.isEmpty)
        #expect(item.refresh == nil)
        #expect(item.filters.map(\.op.words) == [["кофе"]])
        #expect(item.filters.map(\.op.payments) == [[]])
    }
    
    // MARK: - Figures
    
    @Test func nothingFoundHasNoTotalAndAZeroTotalStays() throws {
        let usage = try Usage()
        var card = card(SearchQuery(preset: .thisMonth))
        
        card.count = 0
        #expect(item(for: card, in: usage).total == nil)
        #expect(item(for: card, in: usage).summary == item(for: card, in: usage).emptyText)
        
        card.count = 2
        #expect(item(for: card, in: usage).total != nil)
    }
    
    @Test func anEmptyPeriodShowsZeroBesideTheComparedSum() throws {
        let usage = try Usage()
        var spent = card(SearchQuery(intent: .compare, from: "2026-11-01", to: "2026-11-28", compareFrom: "2026-10-01", compareTo: "2026-10-31"))
        spent.count = 0
        spent.recordCount = 0
        spent.comparison = SearchComparison(from: "2026-10-01", to: "2026-10-31", total: 500)
        var received = spent
        received.isIncome = true
        var nothing = spent
        nothing.comparison?.total = 0
        let october = CardPeriodFormatter(locale: LanguageManager.shared.locale, calendar: Fixture.calendar, now: Usage.now)
            .title(from: Fixture.day("2026-10-01"), to: Fixture.day("2026-10-31"), day: Usage.now)
        
        let items = [spent, received].map { item(for: $0, in: usage) }
        
        #expect(items.map(\.title) == [L10n("Assistant.spent"), L10n("Assistant.received")])
        #expect(items.allSatisfy { $0.emptyText == nil && $0.total == money(0) })
        #expect(items.allSatisfy { $0.notes == [String(format: L10n("Chat.compare.less"), money(500).full, october)] })
        #expect(item(for: nothing, in: usage).emptyText == L10n("Chat.nothingFound"))
        #expect(item(for: nothing, in: usage).total == nil)
    }
    
    @Test func incomeIsAFigureAndTheComparisonIsTheFirstNote() throws {
        let usage = try Usage()
        var card = card(SearchQuery(from: "2026-11-01", to: "2026-11-28", compareFrom: "2026-10-01", compareTo: "2026-10-31"))
        card.total = 700
        card.income = 3_000
        card.missingRates = 2
        card.comparison = SearchComparison(from: "2026-10-01", to: "2026-10-31", total: 500)
        var same = card
        same.comparison?.total = Decimal(string: "700.001")!
        let october = CardPeriodFormatter(locale: LanguageManager.shared.locale, calendar: Fixture.calendar, now: Usage.now)
            .title(from: Fixture.day("2026-10-01"), to: Fixture.day("2026-10-31"), day: Usage.now)
        
        let shown = item(for: card, in: usage)
        
        #expect(shown.figures == [CardFigureItem(id: 0, title: L10n("Income.title"), amount: money(3_000))])
        #expect(shown.notes == [String(format: L10n("Chat.compare.more"), money(200).full, october), CostSummary.excludedText(count: 2)].compactMap(\.self))
        #expect(item(for: same, in: usage).notes.first == String(format: L10n("Compare.same"), october))
    }
    
    @Test func theTotalInTheAskedCurrencyIsAFigure() throws {
        let usage = try Usage()
        let locale = LanguageManager.shared.locale
        var card = card(SearchQuery(toCurrency: "USD", preset: .thisMonth))
        card.total = 2_000
        card.converted = MoneyValue(amount: Decimal(string: "22.222")!, code: "USD")
        
        let figures = item(for: card, in: usage).figures
        
        #expect(figures.map(\.title) == [locale.localizedString(forCurrencyCode: "USD")?.capitalizedFirst(with: locale)])
        #expect(figures.map(\.amount) == [MoneyFormatter(locale: locale).trimmedStrings(Decimal(string: "22.22")!, code: "USD")])
    }
    
    // MARK: - Rankings
    
    @Test func aRankingHasATitleAndNoTotal() throws {
        let usage = try Usage()
        let records = try (0..<7).map { TargetRef.spend(try usage.spend(100, on: "2026-11-1\($0)").id) }
        let sorts: [SearchSort] = [.largest, .smallest, .newest, .oldest]
        let items = sorts.map { sort in
            var card = card(SearchQuery(sort: sort, preset: .thisMonth))
            card.total = 700
            card.count = 9
            card.recordCount = 9
            card.records = records
            return item(for: card, in: usage)
        }
        let all = try #require(items[0].all)
        
        #expect(items.map(\.title) == [L10n("Chat.sort.largest"), L10n("Chat.sort.smallest"), L10n("Chat.sort.newest"), L10n("Chat.sort.oldest")])
        #expect(items.allSatisfy { $0.total == nil && $0.emptyText == nil && $0.rows.count == 7 })
        #expect(items[0].moreTitle == String(format: L10n("Assistant.showAll"), 7))
        #expect(all.title == L10n("\(9) Assistant.allRecords"))
        #expect(all.route.title == L10n("Assistant.spent"))
        #expect(!all.route.query.kinds.contains(.income) && all.route.query.kinds.count == 3)
        #expect(all.route.query.sort == nil)
    }
    
    @Test func aRankingPastItsLastEntryFoundNothing() throws {
        let usage = try Usage()
        var card = card(SearchQuery(sort: .largest, limit: 1, skip: 5, preset: .thisMonth))
        card.count = 3
        
        let item = item(for: card, in: usage)
        
        #expect(item.emptyText == L10n("Chat.nothingFound"))
        #expect(item.summary == item.emptyText)
    }
    
    @Test func frequentPlacesAreRowsWithoutARest() throws {
        let usage = try Usage()
        var card = card(SearchQuery(sort: .frequent, limit: 1, preset: .thisMonth))
        card.total = 900
        card.count = 5
        card.groups = [SearchGroupLine(key: "nikora", label: "Nikora", total: 600, count: 3)]
        card.groupCount = 2
        
        let item = item(for: card, in: usage)
        
        #expect(item.title == L10n("Chat.sort.frequent"))
        #expect(item.total == nil)
        #expect(item.groups.map(\.title) == ["Nikora"])
        #expect(item.groups.map(\.subtitle) == [L10n("\(3) Chat.records")])
        #expect(item.all?.route.query.kinds == [.spending])
    }
    
    // MARK: - Evidence
    
    @Test func aCardShowsOneKindOfEvidence() throws {
        let usage = try Usage()
        let records = try (0..<7).map { TargetRef.spend(try usage.spend(100, on: "2026-11-1\($0)").id) }
        var plain = card(SearchQuery(intent: .total, preset: .thisMonth))
        plain.records = records
        plain.recordCount = 7
        var found = plain
        found.query.intent = .find
        var short = plain
        short.records = Array(records.prefix(3))
        short.recordCount = 3
        var grouped = found
        grouped.query.group = .category
        grouped.total = 700
        grouped.groups = [SearchGroupLine(key: "none", label: "", total: 700, count: 7)]
        
        #expect(item(for: plain, in: usage).rows.count == 3)
        #expect(item(for: plain, in: usage).all?.title == L10n("\(7) Assistant.allRecords"))
        #expect(item(for: found, in: usage).rows.count == 5)
        #expect(item(for: short, in: usage).all == nil)
        
        let categories = item(for: grouped, in: usage)
        
        #expect(categories.categories?.rows.count == 1)
        #expect(categories.rows.isEmpty && categories.groups.isEmpty)
        #expect(categories.all?.title == L10n("\(7) Assistant.allRecords"))
    }
    
    @Test func sharesOfCategoriesAddUpToTheTotal() throws {
        let usage = try Usage()
        let (grouped, categories) = try groupedCard(in: usage)
        var monthly = grouped
        monthly.query.group = .month
        
        let shares = try #require(item(for: grouped, in: usage).categories)
        let rest = try #require(item(for: monthly, in: usage).groups.last)
        
        #expect(shares.allShares.map(\.amount) == [600, 300, 100])
        #expect(shares.rows.map(\.id) == categories.map(\.id.uuidString) + [CostShare.otherID])
        #expect(shares.rows.last?.title == L10n("Goals.others"))
        #expect(shares.rows.last?.route == nil)
        #expect(item(for: monthly, in: usage).categories == nil)
        #expect(rest.amount == money(100))
        #expect(rest.route == nil)
    }
    
    @Test func comparedCategoriesAreOrderedByTheirChange() throws {
        let usage = try Usage()
        var (card, categories) = try groupedCard(in: usage)
        card.groups[0].compareTotal = 580
        card.groups[1].compareTotal = 450
        card.comparison = SearchComparison(from: "2026-10-01", to: "2026-10-31", total: 1_130)
        
        let shown = item(for: card, in: usage)
        
        #expect(shown.categories == nil)
        #expect(shown.groups.map(\.id) == [categories[1], categories[0]].map(\.id.uuidString) + [CostShare.otherID])
        #expect(shown.groups.map(\.change) == [-150, 20, 0].map { signed($0) })
        #expect(shown.groups.first?.color == .category(index: categories[1].colorIndex))
    }
    
    // MARK: - Records
    
    @Test func groupsOpenTheirRecordsInsideThePeriodOfTheCard() throws {
        let usage = try Usage()
        let (grouped, categories) = try groupedCard(in: usage)
        var monthly = card(SearchQuery(words: ["кофе"], from: "2026-09-15", to: "2026-11-10", group: .month))
        monthly.total = 300
        monthly.groups = ["2026-11", "2026-10", "2026-09"].map { SearchGroupLine(key: $0, label: $0, total: 100, count: 1) }
        var daily = monthly
        daily.query.group = .day
        daily.groups = [SearchGroupLine(key: "2026-10-05", label: "2026-10-05", total: 300, count: 1)]
        
        let category = try #require(item(for: grouped, in: usage).categories?.rows.first?.route)
        let months = item(for: monthly, in: usage).groups.compactMap(\.route)
        let day = try #require(item(for: daily, in: usage).groups.first?.route)
        
        #expect(category.title == categories[0].title)
        #expect(category.query == SearchQuery(kinds: [.spending], categoryIDs: [categories[0].id], from: "2026-11-01", to: "2026-11-28"))
        #expect(months.map { [$0.query.from, $0.query.to] } == [["2026-11-01", "2026-11-10"], ["2026-10-01", "2026-10-31"], ["2026-09-15", "2026-09-30"]])
        #expect(months.allSatisfy { $0.query.words == ["кофе"] && $0.query.group == .none && !$0.query.kinds.contains(.income) })
        #expect([day.query.from, day.query.to] == ["2026-10-05", "2026-10-05"])
    }
    
    @Test func weeksOpenTheirDaysAndWeekdaysAreOnlyNamed() throws {
        let usage = try Usage()
        let locale = LanguageManager.shared.locale
        var weekly = card(SearchQuery(from: "2026-11-04", to: "2026-11-28", group: .week))
        weekly.total = 100
        weekly.groups = [SearchGroupLine(key: "2026-11-02", label: "2026-11-02", total: 100, count: 1)]
        var byDay = weekly
        byDay.query.group = .weekday
        byDay.groups = [SearchGroupLine(key: "3", label: "3", total: 100, count: 1)]
        var calendar = Fixture.calendar
        calendar.locale = locale
        
        let week = try #require(item(for: weekly, in: usage).groups.first)
        let weekday = try #require(item(for: byDay, in: usage).groups.first)
        let periods = CardPeriodFormatter(locale: locale, calendar: Fixture.calendar, now: Usage.now)
        
        #expect(week.title == periods.text(from: Fixture.day("2026-11-02"), to: Fixture.day("2026-11-08")))
        #expect([week.route?.query.from, week.route?.query.to] == ["2026-11-04", "2026-11-08"])
        #expect(weekday.title == calendar.standaloneWeekdaySymbols[2].capitalizedFirst(with: locale))
        #expect(weekday.route == nil)
    }
    
    @Test func hiddenCategoriesAreCountedInTheRest() throws {
        let usage = try Usage()
        var (card, _) = try groupedCard(in: usage)
        card.groupCount = 6
        
        #expect(item(for: card, in: usage).categories?.rows.last?.title == L10n("\(4) Assistant.moreCategories"))
    }
    
    @Test func placesAndGroupsOfOnePaymentOpenNothing() throws {
        let usage = try Usage()
        let netflix = try usage.payment("Netflix", 799, first: "2026-10-05")
        var places = card(SearchQuery(group: .place, preset: .thisMonth))
        places.total = 100
        places.groups = [SearchGroupLine(key: "nikora", label: "Nikora", total: 100, count: 1)]
        var charges = card(SearchQuery(paymentIDs: [netflix.id], group: .month, preset: .thisMonth))
        charges.total = 799
        charges.groups = [SearchGroupLine(key: "2026-11", label: "2026-11", total: 799, count: 1)]
        
        #expect(item(for: places, in: usage).groups.map(\.route) == [nil])
        #expect(item(for: charges, in: usage).groups.map(\.route) == [nil])
        #expect(item(for: charges, in: usage).all?.route.query.paymentIDs == [netflix.id])
    }
    
    // MARK: - Helpers
    
    private func card(_ query: SearchQuery) -> SearchCard {
        SearchCard(query: query, day: "2026-11-28", baseCode: Usage.baseCode, count: 1, recordCount: 1)
    }
    
    private func groupedCard(in usage: Usage) throws -> (card: SearchCard, categories: [PaymentCategory]) {
        let categories = Array(usage.categories.categories.filter { $0.kind == .spending }.prefix(2))
        try #require(categories.count == 2)
        
        var card = card(SearchQuery(group: .category, preset: .thisMonth))
        card.total = 1_000
        card.count = 3
        card.groups = zip(categories, [Decimal(600), 300]).map { SearchGroupLine(key: $0.id.uuidString, label: "", total: $1, count: 1) }
        return (card, categories)
    }
    
    private func money(_ amount: Decimal) -> MoneyStrings {
        MoneyFormatter(locale: LanguageManager.shared.locale).trimmedStrings(amount, code: Usage.baseCode)
    }
    
    private func signed(_ amount: Decimal) -> String {
        MoneyFormatter(locale: LanguageManager.shared.locale).signedStrings(amount, code: Usage.baseCode).full
    }
    
    private func item(for card: SearchCard, in usage: Usage, at now: Date = Usage.now) -> AnswerCardItem {
        usage.run(at: now) {
            let locale = LanguageManager.shared.locale
            let factory = AnswerCardFactory(
                locale: locale,
                calendar: Fixture.calendar,
                now: now,
                rows: usage.cardRows(at: now),
                ops: CardOpFactory(calendar: Fixture.calendar, now: now),
                ages: CardAgeFormatter(locale: locale, calendar: Fixture.calendar, now: now)
            )
            return factory.item(for: card, id: UUID())
        }
    }
}
