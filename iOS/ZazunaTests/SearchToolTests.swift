//
//  SearchToolTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

struct SearchToolTests {
    private var categories: [PaymentCategory] {
        [
            PaymentCategory(id: rent, kind: .expense, sortOrder: 0),
            PaymentCategory(id: food, kind: .spending, sortOrder: 0),
            PaymentCategory(id: taxi, kind: .spending, sortOrder: 1)
        ]
    }
    
    private var names: [UUID: String] {
        [food: "Food", taxi: "Taxi", rent: "Rent"]
    }
    
    private let food = UUID()
    private let taxi = UUID()
    private let rent = UUID()
    private let today = Fixture.moment("2026-12-15", 15)
    private let netflix = Fixture.payment(name: "Netflix", amount: 10, code: "USD", first: "2026-01-05")
    private let flat: Payment
    private let spends: [Spend]
    
    init() {
        var flat = Fixture.payment(name: "Flat", kind: .expense, amount: 30_000, first: "2026-01-01")
        flat.categoryID = rent
        self.flat = flat
        spends = [
            Fixture.record(.spending, 1_000, on: "2026-11-03", note: "Nikora", categoryID: food),
            Fixture.record(.spending, 500, on: "2026-11-10", note: "Nikora", categoryID: food),
            Fixture.record(.spending, 300, on: "2026-11-12", note: "Bolt", categoryID: taxi),
            Fixture.record(.spending, 200, on: "2026-11-20", note: "Bolt", categoryID: taxi),
            Fixture.record(.spending, 800, on: "2026-10-05", note: "Spar", categoryID: food),
            Fixture.record(.spending, 400, on: "2026-12-02", note: "Nikora", categoryID: food)
        ]
    }
    
    // MARK: - Periods
    
    @Test func eachQuestionHasItsOwnPeriod() {
        let presets = [
            AssistantOp(kind: .search, intent: .total),
            AssistantOp(kind: .search, intent: .compare),
            AssistantOp(kind: .search, intent: .total, words: ["year"]),
            AssistantOp(kind: .search, intent: .explain),
            AssistantOp(kind: .search, intent: .total, group: .month),
            AssistantOp(kind: .search, intent: .find),
            AssistantOp(kind: .search, intent: .total, sort: .largest),
            AssistantOp(kind: .search, intent: .total, span: .all)
        ].map { query(of: $0).preset }
        
        #expect(presets == [.thisMonth, .thisMonth, .thisMonth, .lastThreeMonths, .lastThreeMonths, .allTime, .allTime, .allTime])
    }
    
    @Test func recentIsTheThreeFinishedMonths() {
        let recent = query(of: AssistantOp(kind: .search, span: .recent))
        let named = query(of: AssistantOp(kind: .search, from: "2026-10-01", to: "2026-12-31", span: .recent))
        
        #expect([recent.from, recent.to] == ["2026-09-01", "2026-11-30"])
        #expect(recent.preset == nil)
        #expect([named.from, named.to] == ["2026-10-01", "2026-12-15"])
    }
    
    @Test func aMonthSoFarIsSetAgainstTheSameDaysOfTheOther() {
        let november = (from: "2026-11-01", to: "2026-11-30")
        let december = (from: "2026-12-01", to: "2026-12-31")
        
        #expect(compared(december, november) == ["2026-12-01", "2026-12-15", "2026-11-01", "2026-11-15"])
        #expect(compared(november, december) == ["2026-11-01", "2026-11-15", "2026-12-01", "2026-12-15"])
        #expect(compared(november, (from: "2026-10-01", to: "2026-10-31")) == ["2026-11-01", "2026-11-30", "2026-10-01", "2026-10-31"])
        #expect(compared(december, (from: "2026-11-01", to: "2026-11-10")) == ["2026-12-01", "2026-12-15", "2026-11-01", "2026-11-10"])
        #expect(compared(december, (from: "2026-12-10", to: "2026-12-20")) == ["2026-12-01", "2026-12-15", "2026-12-10", "2026-12-15"])
    }
    
    @Test func aNamedPeriodIsSetAgainstTheSameOneOfToday() {
        let october = compared(with: ("2026-10-01", "2026-10-31"))
        let week = compared(with: ("2026-12-07", "2026-12-13"))
        let year = compared(with: ("2025-01-01", "2025-12-31"))
        let yesterday = compared(with: ("2026-12-14", "2026-12-14"))
        
        #expect(days(of: october) == ["2026-12-01", "2026-12-15", "2026-10-01", "2026-10-15"])
        #expect(days(of: week) == ["2026-12-14", "2026-12-15", "2026-12-07", "2026-12-08"])
        #expect(days(of: year) == ["2026-01-01", "2026-12-15", "2025-01-01", "2025-12-15"])
        #expect(days(of: yesterday) == ["2026-12-15", "2026-12-15", "2026-12-14", "2026-12-14"])
        #expect(days(of: compared(with: ("2026-08-01", "2026-09-30"))) == ["2026-12-01", "2026-12-15", "2026-08-01", "2026-08-15"])
        #expect([october, week, year, yesterday].allSatisfy { $0.preset == nil })
    }
    
    @Test func aNamedPeriodThatIsStillRunningKeepsThisMonth() {
        let running = compared(with: ("2026-12-14", "2026-12-20"))
        let total = query(of: AssistantOp(kind: .search, intent: .total, compareFrom: "2026-10-01", compareTo: "2026-10-31"))
        
        #expect(running.preset == .thisMonth)
        #expect(compared(with: ("2027-01-01", "2027-01-31")).preset == .thisMonth)
        #expect(total.preset == .thisMonth)
    }
    
    @Test func aPeriodThatEndsTodayIsStillRunning() {
        let lastDay = Fixture.moment("2026-11-30", 15)
        
        #expect(compared(("2026-12-01", "2026-12-15"), ("2026-10-01", "2026-10-31")) == ["2026-12-01", "2026-12-15", "2026-10-01", "2026-10-15"])
        #expect(compared(("2026-11-01", "2026-11-30"), ("2026-12-01", "2026-12-15")) == ["2026-11-01", "2026-11-15", "2026-12-01", "2026-12-15"])
        #expect(compared(("2026-12-09", "2026-12-15"), ("2026-12-02", "2026-12-08")) == ["2026-12-09", "2026-12-15", "2026-12-02", "2026-12-08"])
        #expect(compared(("2026-11-01", "2026-11-30"), ("2026-10-01", "2026-10-31"), on: lastDay) == ["2026-11-01", "2026-11-30", "2026-10-01", "2026-10-31"])
        #expect(compared(("2026-11-16", "2026-11-30"), ("2026-10-01", "2026-10-31"), on: lastDay) == ["2026-11-16", "2026-11-30", "2026-10-01", "2026-10-15"])
    }
    
    @Test func aRunningPeriodIsSetAgainstTheStartOfTheOneBefore() {
        let week = AssistantOp(kind: .search, intent: .compare, from: "2026-12-14", to: "2026-12-20")
        let month = AssistantOp(kind: .search, intent: .compare, from: "2026-12-01", to: "2026-12-31")
        let days20 = AssistantOp(kind: .search, intent: .compare, from: "2026-12-01", to: "2026-12-20")
        let year = AssistantOp(kind: .search, intent: .compare, from: "2026-01-01", to: "2026-12-31")
        let total = AssistantOp(kind: .search, intent: .total, from: "2026-12-14", to: "2026-12-20")
        let finished = AssistantOp(kind: .search, intent: .compare, from: "2026-11-01", to: "2026-11-30")
        
        #expect(days(of: query(of: week)) == ["2026-12-14", "2026-12-15", "2026-12-07", "2026-12-08"])
        #expect(days(of: query(of: month)) == ["2026-12-01", "2026-12-15", "2026-11-01", "2026-11-15"])
        #expect(days(of: query(of: days20)) == ["2026-12-01", "2026-12-15", "2026-11-01", "2026-11-15"])
        #expect(days(of: query(of: year)) == ["2026-01-01", "2026-12-15", "2025-01-01", "2025-12-15"])
        #expect(days(of: query(of: total)) == ["2026-12-14", "2026-12-15", "", ""])
        #expect(days(of: query(of: finished)) == ["2026-11-01", "2026-11-30", "", ""])
    }
    
    @Test func sinceIncomeStartsWithTheLatestRegularOne() {
        let plan = Fixture.plan()
        let salary = Fixture.record(.income, 90_000, on: "2026-12-05", plan: plan, planDay: "2026-12-05")
        let gift = Fixture.record(.income, 1_000, on: "2026-12-10")
        let op = AssistantOp(kind: .search, span: .sinceIncome)
        
        #expect(query(of: op, incomes: [gift, salary]).from == "2026-12-05")
        #expect(query(of: op, incomes: [gift]).from == "2026-12-10")
        #expect(query(of: op, incomes: [gift]).to == "2026-12-15")
        #expect(query(of: op).preset == .thisMonth)
    }
    
    // MARK: - Numbers and currencies
    
    @Test func aCurrencyBelongsToTheLimitsOrIsShownIn() {
        let limited = query(of: AssistantOp(kind: .search, minAmount: "100", currency: "usd"))
        let shown = query(of: AssistantOp(kind: .search, currency: "USD"))
        let both = query(of: AssistantOp(kind: .search, maxAmount: "5", currency: "USD", toCurrency: "EUR"))
        let odd = query(of: AssistantOp(kind: .search, currency: "dollars"))
        
        #expect([limited.currency, limited.toCurrency] == ["USD", ""])
        #expect([shown.currency, shown.toCurrency] == ["", "USD"])
        #expect([both.currency, both.toCurrency] == ["USD", "EUR"])
        #expect([odd.currency, odd.toCurrency] == ["", ""])
    }
    
    @Test func pagesNeedAnOrder() {
        let latest = query(of: AssistantOp(kind: .search, intent: .find, limit: 3))
        let total = query(of: AssistantOp(kind: .search, intent: .total, limit: 3, skip: 2))
        let compared = query(of: AssistantOp(kind: .search, intent: .compare, sort: .largest, limit: 3))
        let many = query(of: AssistantOp(kind: .search, sort: .largest, limit: 50))
        
        #expect(latest.sort == .newest && latest.limit == 3)
        #expect(total.sort == nil && total.limit == 0 && total.skip == 0)
        #expect(compared.sort == nil && compared.limit == 0)
        #expect(many.limit == 20)
    }
    
    // MARK: - Totals
    
    @Test func thisMonthIsSetAgainstTheSameDaysOfTheMonthsBefore() {
        let whole = section(SearchQuery(preset: .thisMonth))
        let food = section(SearchQuery(categoryIDs: [food], preset: .thisMonth))
        let usual = "usual total by this day of the month, average of September, October and November"
        
        #expect(fact("total", in: whole) == money(31_300))
        #expect(fact("total of the whole last month", in: whole) == money(32_900))
        #expect(fact(usual, in: whole) == money(Decimal(string: "31766.67")!))
        #expect(fact("total below the usual by", in: whole) == money(Decimal(string: "466.67")!))
        #expect(fact("total", in: food) == money(400))
        #expect(fact(usual, in: food) == money(Decimal(string: "766.67")!))
    }
    
    @Test func aFinishedMonthNamesTheMonthBefore() {
        let section = section(SearchQuery(kinds: [.spending], from: "2026-11-01", to: "2026-11-30"))
        
        #expect(fact("total in October, the month before", in: section) == money(800))
        #expect(fact("usual month total, average of August, September and October", in: section) == money(Decimal(string: "266.67")!))
        #expect(fact("total above the usual by", in: section) == money(Decimal(string: "1733.33")!))
        #expect(!labels(of: section).contains("total of the whole last month"))
    }
    
    @Test func aSingleMonthBeforeIsNamedAndNotCalledUsual() {
        let section = section(SearchQuery(preset: .thisMonth), spends: [
            Fixture.record(.spending, 100, on: "2026-11-05"), Fixture.record(.spending, 900, on: "2026-11-25"), Fixture.record(.spending, 150, on: "2026-12-05")
        ], payments: [])
        
        #expect(fact("total of the whole last month", in: section) == money(1_000))
        #expect(fact("total by this day of the month in November", in: section) == money(100))
        #expect(fact("total above the same days of November by", in: section) == money(50))
        #expect(!labels(of: section).contains { $0.contains("usual") })
    }
    
    @Test func onlyAMonthIsSetAgainstTheUsual() {
        let queries = [
            SearchQuery(from: "2026-11-01", to: "2026-11-20"),
            SearchQuery(from: "2026-10-01", to: "2026-11-30"),
            SearchQuery(intent: .compare, from: "2026-11-01", to: "2026-11-30"),
            SearchQuery(from: "2026-11-01", to: "2026-11-30", sort: .largest)
        ]
        
        #expect(queries.allSatisfy { !labels(of: section($0)).contains { $0.contains("usual") || $0.contains("month before") } })
    }
    
    @Test func anEmptyMonthStillShowsWhatIsUsual() {
        let taxi = section(SearchQuery(categoryIDs: [taxi], preset: .thisMonth))
        
        #expect(taxi?.opLine.hasSuffix("nothing found") == true)
        #expect(fact("total", in: taxi) == money(0))
        #expect(fact("total of the whole last month", in: taxi) == money(500))
        #expect(fact("total below the usual by", in: taxi) == money(100))
    }
    
    @Test func averagesAndSharesComeReady() {
        let months = section(SearchQuery(kinds: [.spending], from: "2026-09-01", to: "2026-11-30"))
        let started = section(SearchQuery(from: "2026-09-01", to: "2026-11-30"), payments: [])
        let short = section(SearchQuery(categoryIDs: [food], from: "2026-11-01", to: "2026-11-30"))
        
        #expect(fact("days in the period", in: months) == .count(91))
        #expect(fact("records found", in: months) == .count(5))
        #expect(fact("average a month", in: months) == money(Decimal(string: "933.33")!))
        #expect(fact("average a record", in: months) == money(560))
        #expect(fact("average a month since the first record", in: started) == money(1_400))
        #expect(fact("share of all spending in the period", in: short) == .percent(5))
        #expect(!labels(of: short).contains { $0.hasPrefix("average a month") })
        #expect(!labels(of: started).contains { $0.hasPrefix("share") })
    }
    
    @Test func allTimeStartsWithTheFirstRecord() {
        let section = section(SearchQuery(kinds: [.spending], preset: .allTime))
        
        #expect(fact("period", in: section) == .period(from: "2026-10-05", to: "2026-12-15"))
        #expect(fact("days in the period", in: section) == .count(72))
        #expect(section?.opLine.contains("; all time; ") == true)
    }
    
    @Test func theTotalIsAlsoShownInTheAskedCurrency() {
        let query = SearchQuery(kinds: [.spending], from: "2026-11-01", to: "2026-11-30", toCurrency: "USD")
        let shown = run(query)
        let lost = run(query, rates: nil)
        
        #expect(fact("total in USD", in: shown.section) == .money(MoneyValue(amount: Decimal(string: "22.22")!, code: "USD")))
        #expect(card(shown)?.converted.map { $0.amount.rounded(fractionDigits: 2) } == Decimal(string: "22.22"))
        #expect(card(shown)?.converted?.code == "USD")
        #expect(lost.section?.opLine.contains("no exchange rate for USD") == true)
        #expect(card(lost)?.converted == nil)
    }
    
    @Test func limitsAreNamedInTheirOwnCurrency() {
        let output = run(SearchQuery(intent: .find, kinds: [.spending, .subscription], from: "2026-11-01", to: "2026-11-30", minAmount: 10, currency: "USD"))
        
        #expect(card(output)?.recordCount == 2)
        #expect(fact("minimum amount", in: output.section) == .money(MoneyValue(amount: 10, code: "USD")))
        #expect(output.section?.facts.filter { $0.label == "amount in USD" }.map(\.value) == [
            .money(MoneyValue(amount: 10, code: "USD")), .money(MoneyValue(amount: Decimal(string: "11.11")!, code: "USD"))
        ])
    }
    
    // MARK: - Comparisons
    
    @Test func anEmptyPeriodIsComparedAsZero() throws {
        let query = SearchQuery(intent: .compare, categoryIDs: [taxi], from: "2026-12-01", to: "2026-12-15", compareFrom: "2026-11-01", compareTo: "2026-11-30")
        var grouped = query
        grouped.group = .category
        let output = run(query)
        let section = try #require(output.section)
        let byCategory = run(grouped)
        
        #expect(!output.isEmpty)
        #expect(section.opLine == "search compare: kinds one_time, subscription, bill; categories {0}; places by change, largest first")
        #expect(labels(of: section) == ["period", "compared with", "total", "compared total", "total below compared by"])
        #expect(fact("total", in: section) == money(0))
        #expect(fact("compared total", in: section) == money(500))
        #expect(fact("total below compared by", in: section) == money(500))
        #expect(section.rows.map(\.name) == ["Taxi", "Bolt"])
        #expect(facts(of: 1, in: section) == ["total": money(0), "compared total": money(500), "below compared by": money(500)])
        #expect(card(output)?.count == 0)
        #expect(card(output)?.comparison?.total == Decimal(500))
        #expect(byCategory.section?.opLine.contains("grouped by category, rows by total, high to low") == true)
        #expect(card(byCategory)?.groups.map(\.compareTotal) == [500])
    }
    
    @Test func anEmptyPeriodOfIncomeIsComparedAsZero() {
        let salary = Fixture.record(.income, 90_000, on: "2026-11-05", note: "Salary")
        let query = SearchQuery(intent: .compare, kinds: [.income], from: "2026-12-01", to: "2026-12-15", compareFrom: "2026-11-01", compareTo: "2026-11-30")
        let output = run(query, incomes: [salary])
        
        #expect(!output.isEmpty)
        #expect(output.section?.opLine == "search compare: kinds income; places by change, largest first")
        #expect(fact("total", in: output.section) == money(0))
        #expect(fact("compared total", in: output.section) == money(90_000))
        #expect(fact("total below compared by", in: output.section) == money(90_000))
        #expect(card(output)?.isIncome == true)
        #expect(card(output)?.comparison?.total == Decimal(90_000))
    }
    
    @Test func twoEmptyPeriodsFindNothing() {
        let query = SearchQuery(intent: .compare, words: ["pizza"], from: "2026-12-01", to: "2026-12-15", compareFrom: "2026-11-01", compareTo: "2026-11-30")
        let output = run(query)
        let received = run(SearchQuery(intent: .compare, from: "2026-08-01", to: "2026-08-31"), incomes: [Fixture.record(.income, 100, on: "2026-07-05")], payments: [])
        
        #expect(output.isEmpty)
        #expect(output.section?.opLine.hasSuffix("; nothing found") == true)
        #expect(labels(of: output.section) == ["period", "compared with"])
        #expect(received.isEmpty)
        #expect(received.section?.opLine.hasSuffix("; nothing found") == true)
    }
    
    @Test func recordsWithoutARateInTheComparedPeriodAreCounted() {
        let hotel = Fixture.record(.spending, 5, on: "2026-11-10", code: "XYZ", note: "Hotel")
        let gift = Fixture.record(.income, 5, on: "2026-11-11", code: "XYZ")
        let query = SearchQuery(intent: .compare, from: "2026-12-01", to: "2026-12-15", compareFrom: "2026-11-01", compareTo: "2026-11-15")
        let output = run(query, spends: spends + [hotel], incomes: [gift])
        let priced = run(query)
        
        #expect(card(output)?.missingRates == 1)
        #expect(fact("records without a rate in the compared period", in: output.section) == .count(1))
        #expect(fact("records without a rate", in: output.section) == nil)
        #expect(card(priced)?.missingRates == 0)
        #expect(fact("records without a rate in the compared period", in: priced.section) == nil)
    }
    
    // MARK: - Ranking
    
    @Test func theBiggestExpenseNamesThePurchaseAndTheRegularPayment() throws {
        let laptop = Fixture.record(.spending, 40_000, on: "2026-03-14", note: "Laptop")
        let output = run(SearchQuery(intent: .find, sort: .largest, limit: 1, preset: .allTime), spends: spends + [laptop])
        let section = try #require(output.section)
        
        #expect(section.opLine == "search find: kinds one_time, subscription, bill; all time; entries by amount, largest first; {0} shown")
        #expect(section.rows == [ResultRow(name: "Laptop", codes: ["one-time expense"]), ResultRow(name: "Flat", codes: ["bill"])])
        #expect(facts(of: 0, in: section) == [
            "amount": money(40_000), "day": .day("2026-03-14"), "biggest one-time expense": money(40_000)
        ])
        #expect(facts(of: 1, in: section) == [
            "biggest regular payment, one charge": money(30_000), "times": .count(12), "total": money(360_000)
        ])
        #expect(fact("total of the shown records", in: section) == money(40_000))
        #expect(fact("total of all matching records", in: section) == money(414_000))
        #expect(!labels(of: section).contains { $0.hasPrefix("average") })
    }
    
    @Test func theSecondBiggestIsTheNextEntry() throws {
        let output = run(SearchQuery(intent: .find, sort: .largest, limit: 1, skip: 1, preset: .allTime))
        let section = try #require(output.section)
        let card = try #require(self.card(output))
        
        #expect(section.opLine.hasSuffix("entries by amount, largest first; 1 skipped; {0} shown"))
        #expect(section.rows == [ResultRow(name: "Nikora", codes: ["one-time expense"])])
        #expect(card.records == [.spend(spends[0].id)])
        #expect(card.top == [SearchTopRow(name: "Nikora", amount: MoneyValue(amount: 1_000, code: Usage.baseCode), day: "2026-11-03")])
    }
    
    @Test func aRankingCardKeepsItsEntriesAndCountsOneSide() throws {
        let incomes = [Fixture.record(.income, 90_000, on: "2026-11-05", note: "Salary")]
        let query = SearchQuery(from: "2026-11-01", to: "2026-11-30", sort: .largest, limit: 5)
        let card = try #require(self.card(run(query, incomes: incomes)))
        
        #expect(card.records == [.charge(payment: flat.id, day: "2026-11-01"), .spend(spends[0].id), .charge(payment: netflix.id, day: "2026-11-05"), .spend(spends[1].id), .spend(spends[2].id)])
        #expect(card.top.map(\.name) == ["Flat", "Nikora", "Netflix"])
        #expect(card.recordCount == 6)
        #expect(card.income == nil)
    }
    
    @Test func latestRecordsAreListedByDay() throws {
        let output = run(SearchQuery(intent: .find, words: ["nikora"], sort: .newest, limit: 1, preset: .allTime))
        let section = try #require(output.section)
        
        #expect(section.opLine.hasSuffix("records by day, newest first; {1} shown"))
        #expect(facts(of: 1, in: section) == ["amount": money(400), "day": .day("2026-12-02")])
        #expect(card(output)?.records == [.spend(spends[5].id)])
    }
    
    @Test func aRecordWithoutARateIsNeitherTheBiggestNorTheSmallest() throws {
        let hotel = Fixture.record(.spending, 5, on: "2026-11-15", code: "XYZ", note: "Hotel")
        let query = SearchQuery(intent: .find, kinds: [.spending], from: "2026-11-01", to: "2026-11-30")
        let mixed = try #require(section(query, spends: spends + [hotel]))
        let alone = try #require(section(query, spends: [hotel, spends[0]]))
        let first = mixed.rows.count - 5
        let handles = [first + 4, first].map { AssistantResults.handles(of: [$0]) }
        
        #expect(mixed.rows.suffix(5).map(\.name) == ["Bolt", "Hotel", "Bolt", "Nikora", "Nikora"])
        #expect(mixed.opLine.hasSuffix("records by day, newest first; biggest \(handles[0]); smallest \(handles[1])"))
        #expect(alone.opLine.hasSuffix("records by day, newest first"))
    }
    
    @Test func frequentPlacesAreCounted() throws {
        let output = run(SearchQuery(intent: .find, sort: .frequent, limit: 2, preset: .allTime))
        let section = try #require(output.section)
        let card = try #require(self.card(output))
        
        #expect(section.opLine == "search find: kinds one_time; all time; places by number of records, most first; 2 shown")
        #expect(facts(of: 0, in: section) == ["times": .count(3), "total": money(1_900)])
        #expect(card.groups.map(\.label) == ["Nikora", "Bolt"])
        #expect(card.groupCount == 3)
        #expect(card.top.map(\.name) == ["Nikora", "Bolt"])
        #expect(card.records.isEmpty)
    }
    
    @Test func skippingPastTheLastEntryIsEmpty() {
        let output = run(SearchQuery(intent: .find, sort: .largest, limit: 1, skip: 40, preset: .allTime))
        
        #expect(output.isEmpty)
        #expect(output.section?.opLine.hasSuffix("nothing left to show") == true)
    }
    
    @Test func aNamelessRecordIsKnownByItsCategory() throws {
        let nameless = Fixture.record(.spending, 90_000, on: "2026-07-03", categoryID: food)
        let output = run(SearchQuery(intent: .find, kinds: [.spending], sort: .largest, limit: 1, preset: .allTime), spends: [nameless])
        
        #expect(output.section?.rows == [ResultRow(name: "", codes: ["one-time expense", "Food"])])
        #expect(card(output)?.top.map(\.name) == ["Food"])
    }
    
    // MARK: - Groups
    
    @Test func eachGroupingHasItsOwnLength() {
        let places = (1...15).map { Fixture.record(.spending, Decimal($0), on: "2026-11-10", note: "Place \(Character(UnicodeScalar(64 + $0)!))") }
        let days = (1...30).map { Fixture.record(.spending, 10, on: String(format: "2026-11-%02d", $0)) }
        let byPlace = run(SearchQuery(from: "2026-11-01", to: "2026-11-30", group: .place), spends: places, payments: [])
        let byDay = run(SearchQuery(from: "2026-11-01", to: "2026-11-30", group: .day), spends: days, payments: [])
        
        #expect(byPlace.section?.rows.count == 12)
        #expect(fact("other groups total", in: byPlace.section) == money(6))
        #expect(card(byPlace)?.groupCount == 15)
        #expect(byDay.section?.rows.count == 30)
        #expect(!labels(of: byDay.section).contains("other groups total"))
    }
    
    @Test func weeksAndWeekdaysAreNamedByTheirDates() throws {
        let weeks = try #require(section(SearchQuery(kinds: [.spending], from: "2026-11-10", to: "2026-11-12", group: .week)))
        let weekdays = try #require(section(SearchQuery(kinds: [.spending], from: "2026-11-01", to: "2026-11-30", sort: .largest, group: .weekday)))
        let start = try #require(Fixture.calendar.dateInterval(of: .weekOfYear, for: Fixture.day("2026-11-10"))?.start)
        let end = try #require(Fixture.calendar.date(byAdding: .day, value: 6, to: start))
        let names = [start, end].map { Fixture.calendar.dayString(from: $0) }
        
        #expect(weeks.rows.first == ResultRow(name: names[0], codes: ["week"]))
        #expect(facts(of: 0, in: weeks)["week"] == .period(from: names[0], to: names[1]))
        #expect(weekdays.opLine.contains("grouped by weekday, rows by total, high to low; biggest {0}"))
        #expect(weekdays.rows.filter { $0.codes == ["weekday"] }.map(\.name) == ["Tuesday", "Thursday", "Friday"])
        #expect(facts(of: 0, in: weekdays) == ["weekday": .text("Tuesday"), "total": money(1_500)])
    }
    
    @Test func everythingExceptIsSaidInTheLine() {
        let section = section(SearchQuery(kinds: [.spending], categoryIDs: [food], except: true, from: "2026-11-01", to: "2026-11-30"))
        
        #expect(section?.opLine.contains("kinds one_time; everything except categories {0}; ") == true)
        #expect(fact("total", in: section) == money(500))
    }
    
    // MARK: - Categories
    
    @Test func categoriesOfTwoKindsWithOneNameKeepTheirOwnRows() throws {
        let bills = UUID()
        var card = Fixture.payment(name: "Metro card", kind: .expense, amount: 3_000, first: "2026-10-02", last: "2026-10-02")
        card.categoryID = bills
        let snapshot = AssistantSnapshot.reading(
            categories: [PaymentCategory(id: taxi, kind: .spending, sortOrder: 0), PaymentCategory(id: bills, kind: .expense, sortOrder: 0)],
            categoryNames: [taxi: "Transport", bills: "Transport"],
            payments: [card],
            spends: [
                Fixture.record(.spending, 5_000, on: "2026-11-10", note: "Bolt", categoryID: taxi),
                Fixture.record(.spending, 1_000, on: "2026-10-10", note: "Bolt", categoryID: taxi)
            ]
        )
        let compared = try #require(SearchTool().run(SearchQuery(intent: .compare, from: "2026-11-01", to: "2026-11-30"), snapshot: snapshot).section)
        let filtered = try #require(SearchTool().run(SearchQuery(categoryIDs: [taxi, bills], from: "2026-10-01", to: "2026-11-30"), snapshot: snapshot).section)
        
        #expect(compared.rows.prefix(2) == [ResultRow(name: "Transport", codes: ["category", "one-time"]), ResultRow(name: "Transport", codes: ["category", "bills"])])
        #expect(facts(of: 0, in: compared)["above compared by"] == money(4_000))
        #expect(facts(of: 1, in: compared)["below compared by"] == money(3_000))
        #expect(filtered.opLine.contains("categories {0}, {1}"))
    }
    
    @Test func recordsWithoutACategoryAreNotPassedOverInTheOrder() {
        let nameless = [Fixture.record(.spending, 5_000, on: "2026-11-10", note: "Market")]
        let named = [
            Fixture.record(.spending, 300, on: "2026-11-11", note: "Spar", categoryID: food), Fixture.record(.spending, 200, on: "2026-10-11", note: "Spar", categoryID: food)
        ]
        let query = SearchQuery(intent: .compare, kinds: [.spending], from: "2026-11-01", to: "2026-11-30")
        var grouped = query
        grouped.group = .category
        
        let first = section(query, spends: nameless + named)
        let alone = section(query, spends: nameless)
        
        #expect(first?.opLine.contains("; categories by change, largest first, records without a category come first; ") == true)
        #expect(fact("without a category, above compared by", in: first) == money(5_000))
        #expect(alone?.opLine.contains("categories") == false)
        #expect(section(grouped, spends: nameless + named)?.opLine.contains("rows by total, high to low, records without a category come first") == true)
        #expect(section(grouped, spends: nameless)?.opLine.contains("grouped") == false)
        #expect(section(query, spends: named)?.opLine.contains("; categories by change, largest first; ") == true)
    }
    
    // MARK: - Helpers
    
    private func query(of op: AssistantOp, incomes: [Spend] = [], on day: Date? = nil) -> SearchQuery {
        SearchTool.query(of: op, maps: ContextMaps(), incomes: incomes, today: day ?? today, calendar: Fixture.calendar)
    }
    
    private func compared(with other: (from: String, to: String)) -> SearchQuery {
        query(of: AssistantOp(kind: .search, intent: .compare, compareFrom: other.from, compareTo: other.to))
    }
    
    private func compared(_ main: (from: String, to: String), _ other: (from: String, to: String), on day: Date? = nil) -> [String] {
        days(of: query(of: AssistantOp(kind: .search, intent: .compare, from: main.from, to: main.to, compareFrom: other.from, compareTo: other.to), on: day))
    }
    
    private func days(of query: SearchQuery) -> [String] {
        [query.from, query.to, query.compareFrom, query.compareTo]
    }
    
    private func run(
        _ query: SearchQuery,
        spends: [Spend]? = nil,
        incomes: [Spend] = [],
        payments: [Payment]? = nil,
        rates: ExchangeRates? = Fixture.rates
    ) -> ToolOutput {
        var snapshot = AssistantSnapshot.reading(
            categories: categories,
            categoryNames: names,
            payments: payments ?? [netflix, flat],
            spends: spends ?? self.spends,
            incomes: incomes
        )
        snapshot.currency = CurrencySnapshot(baseCode: Usage.baseCode, rates: rates)
        return SearchTool().run(query, snapshot: snapshot)
    }
    
    private func section(_ query: SearchQuery, spends: [Spend]? = nil, payments: [Payment]? = nil) -> ResultSection? {
        run(query, spends: spends, payments: payments).section
    }
    
    private func card(_ output: ToolOutput) -> SearchCard? {
        guard case .search(let card)? = output.cards.first else { return nil }
        return card
    }
    
    private func fact(_ label: String, in section: ResultSection?) -> FactValue? {
        section?.facts.first { $0.row == nil && $0.label == label }?.value
    }
    
    private func facts(of row: Int, in section: ResultSection) -> [String: FactValue] {
        Dictionary(section.facts.filter { $0.row == row }.map { ($0.label, $0.value) }) { first, _ in first }
    }
    
    private func labels(of section: ResultSection?) -> [String] {
        section?.facts.filter { $0.row == nil }.map(\.label) ?? []
    }
    
    private func money(_ amount: Decimal) -> FactValue {
        .money(MoneyValue(amount: amount, code: Usage.baseCode))
    }
}
