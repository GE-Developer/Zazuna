//
//  SearchEngineTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

struct SearchEngineTests {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Tbilisi")!
        return calendar
    }()
    private let taxi = UUID()
    private let food = UUID()
    private let gift = UUID()
    private let netflixID = UUID()
    private let rates = ExchangeRates(rates: ["GEL": 27, "USD": 10, "EUR": 9], updatedAt: .now, nextUpdateAt: .now)
    
    private func day(_ month: Int, _ day: Int, _ year: Int = 2026) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day))!
    }
    
    private var today: Date {
        day(12, 9)
    }
    
    private var engine: SearchEngine {
        SearchEngine(calendar: calendar, today: today)
    }
    
    private var netflix: Payment {
        var netflix = Payment(id: netflixID, name: "Netflix", amount: 15, currencyCode: "USD", cycle: .monthly, firstBillDate: day(1, 5))
        netflix.pastPrices = [PastPrice(amount: 12, end: day(10, 1))]
        netflix.paidAmounts = ["2026-11-05": 14]
        return netflix
    }
    
    private var rent: Payment {
        var rent = Payment(kind: .expense, name: "Rent", amount: 900, currencyCode: "GEL", cycle: .monthly, firstBillDate: day(1, 10))
        rent.paidAmounts = ["2026-06-10": 950, "2026-07-10": 700]
        return rent
    }
    
    private var spends: [Spend] {
        [
            spend(10, on: day(12, 1), category: taxi, note: "Yandex Go"),
            spend(20, on: day(11, 20), category: taxi, note: "Bolt"),
            spend(100, on: day(11, 21), category: food, note: "Nikora"),
            Spend(kind: .spending, amount: 5, currencyCode: "EUR", day: day(12, 2), categoryID: food, note: "Café Étoile")
        ]
    }
    
    private var salary: Spend {
        Spend(kind: .income, amount: 3000, currencyCode: "GEL", baseAmount: 3000, baseCode: "GEL", day: day(11, 30), note: "Salary")
    }
    
    private var categories: [PaymentCategory] {
        [taxi, food, gift].enumerated().map { PaymentCategory(id: $0.element, kind: .spending, sortOrder: $0.offset) }
    }
    
    private func spend(_ amount: Decimal, on day: Date, category: UUID?, note: String) -> Spend {
        Spend(kind: .spending, amount: amount, currencyCode: "GEL", baseAmount: amount, baseCode: "GEL", day: day, categoryID: category, note: note)
    }
    
    private func data(
        adding extra: [Spend] = [],
        payments: [Payment]? = nil,
        currency: CurrencySnapshot? = nil,
        categoryNames: [UUID: String] = [:]
    ) -> SearchData {
        SearchData(
            spends: spends + extra,
            incomes: [salary],
            payments: payments ?? [netflix],
            categories: categories,
            currency: currency ?? CurrencySnapshot(baseCode: "GEL", rates: rates),
            categoryNames: categoryNames
        )
    }
    
    @Test func incomesNeverAddToSpending() {
        let november = engine.run(SearchQuery(from: "2026-11-01", to: "2026-11-30"), data: data())
        #expect(november.main.earned == 3000)
        #expect(november.main.total(income: false) == 20 + 100 + 14 * Decimal(string: "2.7")!)
        #expect(november.main.total == november.main.total(income: false))
        #expect(!november.main.isIncomeOnly)
        
        let received = engine.run(SearchQuery(kinds: [.income], from: "2026-11-01", to: "2026-11-30"), data: data())
        #expect(received.main.isIncomeOnly)
        #expect(received.main.total == 3000)
    }
    
    @Test func wholeMonthsAreComparedWithWholeMonths() {
        let span = engine.previousSpan(start: day(11, 1), stop: day(11, 30))
        #expect(span?.from == day(10, 1))
        #expect(span?.to == day(10, 31))
        
        let monthToDate = engine.previousSpan(start: day(12, 1), stop: day(12, 9))
        #expect(monthToDate?.from == day(11, 1))
        #expect(monthToDate?.to == day(11, 9))
        
        let year = engine.previousSpan(start: day(1, 1), stop: day(12, 31))
        #expect(year?.from == day(1, 1, 2025))
        #expect(year?.to == day(12, 31, 2025))
        
        let days = engine.previousSpan(start: day(11, 10), stop: day(11, 16))
        #expect(days?.from == day(11, 3))
        #expect(days?.to == day(11, 9))
    }
    
    @Test func amountLimitsUseTheBaseCurrency() {
        let big = engine.run(SearchQuery(intent: .find, kinds: [.spending], minAmount: 12, maxAmount: 16), data: data())
        #expect(big.main.records.map(\.name) == ["Café Étoile"])
    }
    
    @Test func findsRecordsByCategoryWordsAndPeriod() {
        let byCategory = engine.run(SearchQuery(categoryIDs: [taxi], from: "2026-11-01", to: "2026-12-31"), data: data())
        #expect(byCategory.main.records.map(\.name) == ["Yandex Go", "Bolt"])
        #expect(byCategory.main.total == 30)
        
        let byWord = engine.run(SearchQuery(intent: .find, words: ["cafe"]), data: data())
        #expect(byWord.main.records.map(\.name) == ["Café Étoile"])
        #expect(byWord.main.total == 15)
        
        let incomes = engine.run(SearchQuery(kinds: [.income]), data: data())
        #expect(incomes.main.records.map(\.name) == ["Salary"])
        
        let big = engine.run(SearchQuery(intent: .find, kinds: [.spending], minAmount: 50), data: data())
        #expect(big.main.records.map(\.name) == ["Nikora"])
    }
    
    @Test func subscriptionChargesComeFromTheScheduleWithTheirDays() {
        let result = engine.run(SearchQuery(intent: .find, paymentIDs: [netflixID], from: "2026-09-01", to: "2026-12-31"), data: data())
        let days = ["2026-12-05", "2026-11-05", "2026-10-05", "2026-09-05"]
        
        #expect(result.main.records.compactMap(\.chargeDay) == days)
        #expect(result.main.records.map(\.amount) == [15, 14, 15, 12])
        #expect(result.main.records.allSatisfy { $0.recordID == netflixID && $0.kind == .subscription })
        #expect(result.main.records.map(\.id) == days.map { "\(netflixID.uuidString)/\($0)" })
        #expect(result.main.total == (15 + 14 + 15 + 12) * Decimal(string: "2.7")!)
    }
    
    @Test func spendRecordsPointAtTheirSpend() {
        let data = data()
        let cafe = data.spends[3]
        let result = engine.run(SearchQuery(intent: .find, words: ["cafe"]), data: data)
        
        #expect(result.main.records.map(\.recordID) == [cafe.id])
        #expect(result.main.records.map(\.id) == [cafe.id.uuidString])
        #expect(result.main.records.allSatisfy { $0.chargeDay == nil })
    }
    
    @Test func comparisonsAndGroups() {
        let result = engine.run(
            SearchQuery(intent: .compare, kinds: [.spending], from: "2026-12-01", to: "2026-12-31", compareFrom: "2026-11-01", compareTo: "2026-11-30", group: .category),
            data: data()
        )
        #expect(result.main.total == 25)
        #expect(result.compare?.total == 120)
        #expect(result.groups.map(\.total) == [15, 10])
        #expect(result.groups.first?.categoryID == food)
        
        let months = engine.run(SearchQuery(kinds: [.spending], group: .month), data: data())
        #expect(months.groups.map(\.total) == [25, 120])
        #expect(months.groups.first?.start == day(12, 1))
        #expect(months.groups.allSatisfy { $0.compareTotal == nil })
        
        let implied = engine.run(SearchQuery(intent: .compare, kinds: [.spending], from: "2026-12-01", to: "2026-12-09"), data: data())
        #expect(implied.compare?.from == day(11, 1))
        #expect(implied.compare?.to == day(11, 9))
    }
    
    @Test func compareGroupsCarryBothPeriodsPerKey() {
        let flowers = spend(40, on: day(11, 25), category: gift, note: "Flowers")
        var query = SearchQuery(intent: .compare, kinds: [.spending], from: "2026-12-01", to: "2026-12-31", compareFrom: "2026-11-01", compareTo: "2026-11-30", group: .category)
        let byCategory = engine.run(query, data: data(adding: [flowers])).groups
        
        #expect(byCategory.map(\.categoryID) == [food, taxi, gift])
        #expect(byCategory.map(\.total) == [15, 10, 0])
        #expect(byCategory.map(\.compareTotal) == [100, 20, 40])
        #expect(byCategory.map(\.count) == [1, 1, 0])
        
        query.group = .place
        let byPlace = engine.run(query, data: data(adding: [flowers])).groups
        
        #expect(byPlace.map(\.name) == ["Café Étoile", "Yandex Go", "Nikora", "Flowers", "Bolt"])
        #expect(byPlace.map(\.compareTotal) == [0, 0, 100, 40, 20])
    }
    
    @Test func anEmptyPeriodIsGroupedByTheSideThatWasAskedFor() {
        let groups = { (kinds: [CategoryKind], grouping: SearchGrouping) in
            engine.run(
                SearchQuery(intent: .compare, kinds: kinds, from: "2026-12-06", to: "2026-12-09", compareFrom: "2026-11-01", compareTo: "2026-11-30", group: grouping),
                data: data()
            ).groups
        }
        let spent = groups([.spending], .category)
        let received = groups([.income], .place)
        
        #expect(spent.map(\.categoryID) == [food, taxi])
        #expect(spent.map(\.total) == [0, 0])
        #expect(spent.map(\.compareTotal) == [100, 20])
        #expect(received.map(\.name) == ["Salary"])
        #expect(received.map(\.total) == [0])
        #expect(received.map(\.compareTotal) == [3_000])
    }
    
    @Test func placesGroupOneNameWrittenDifferently() {
        let again = spend(30, on: day(11, 22), category: taxi, note: "BOLT")
        let places = engine.run(SearchQuery(kinds: [.spending], group: .place), data: data(adding: [again])).groups
        let bolt = places.first { $0.id == "bolt" }
        
        #expect(places.map(\.total) == [100, 50, 15, 10])
        #expect(bolt?.count == 2)
        #expect(bolt?.name == "BOLT")
    }
    
    @Test func aDeletedCategoryCountsAsOther() throws {
        let gone = UUID()
        let lost = spend(7, on: day(12, 3), category: gone, note: "Lost")
        let result = engine.run(SearchQuery(kinds: [.spending], from: "2026-12-01", to: "2026-12-31", group: .category), data: data(adding: [lost]))
        let record = try #require(result.main.records.first { $0.recordID == lost.id })
        
        #expect(record.categoryID == nil)
        #expect(result.groups.map(\.categoryID) == [food, taxi, nil])
        #expect(result.groups.map(\.total) == [15, 10, 7])
        #expect(engine.run(SearchQuery(categoryIDs: [gone]), data: data(adding: [lost])).main.records.isEmpty)
    }
    
    @MainActor
    @Test func dayGroupsEqualTheJournalsDayHeaders() throws {
        let usage = try Usage()
        let spends = try [
            usage.spend(300, on: "2026-11-03", note: "Кафе"),
            usage.spend(5, on: "2026-11-03", code: "USD", note: "Coffee"),
            usage.spend(1_200, on: "2026-11-10", note: "Такси"),
            usage.spend(40, on: "2026-11-27", code: "EUR", note: "Музей")
        ]
        let data = SearchData(spends: spends, incomes: [], payments: [], categories: usage.categories.categories, currency: usage.currency.snapshot)
        let groups = SearchEngine(calendar: Fixture.calendar, today: Usage.today).run(
            SearchQuery(kinds: [.spending], from: "2026-11-01", to: "2026-11-30", group: .day),
            data: data
        ).groups
        let headers = usage.run { SpendItemFactory().days(of: spends, today: Usage.today) }
        let totals = usage.run { groups.map { SpendItemFactory().amount($0.total, kind: .spending, code: Usage.baseCode) } }
        
        #expect(groups.map(\.id) == headers.map(\.id))
        #expect(groups.map(\.count) == headers.map(\.items.count))
        #expect(totals == headers.map(\.total))
    }
    
    @Test func wholeMonthsMatchDynamics() {
        var rent = Payment(kind: .expense, name: "Аренда", amount: 500, currencyCode: "GEL", cycle: .monthly, firstBillDate: day(3, 10))
        rent.pauses = [PausePeriod(start: day(6, 1), end: day(8, 1))]
        let lost = spend(7, on: day(12, 3), category: UUID(), note: "Lost")
        let data = data(adding: [lost], payments: [netflix, rent])
        let months = CashflowCalculator(calendar: calendar).months(
            payments: data.payments,
            spends: data.spends,
            incomes: data.incomes,
            categories: data.categories,
            today: today,
            baseCode: "GEL",
            convert: data.currency.conversion
        )
        
        #expect(months.count == 12)
        
        for month in months {
            let last = calendar.date(byAdding: DateComponents(month: 1, day: -1), to: month.start)!
            let query = SearchQuery(from: calendar.dayString(from: month.start), to: calendar.dayString(from: last))
            let result = engine.run(query, data: data)
            
            #expect(result.main.total(income: false) == month.outgoing.amount)
            #expect(result.main.earned == month.income.amount)
        }
    }
    
    @Test func windowCoversEveryPeriodTheSearchUses() {
        let queries = [
            SearchQuery(),
            SearchQuery(intent: .compare, from: "2026-12-01", to: "2026-12-31", compareFrom: "2026-10-01", compareTo: "2026-10-31"),
            SearchQuery(intent: .compare, from: "2026-11-10", to: "2026-11-16"),
            SearchQuery(intent: .compare, preset: .thisMonth),
            SearchQuery(intent: .compare, preset: .allTime)
        ]
        
        for query in queries {
            let window = engine.window(of: query)
            let result = engine.run(query, data: data())
            let from = min(result.main.from, result.compare?.from ?? result.main.from)
            let to = max(result.main.to, result.compare?.to ?? result.main.to)
            
            #expect(window.start == from)
            #expect(window.end == calendar.date(byAdding: .day, value: 1, to: to))
        }
        
        #expect(engine.window(of: queries[0]).start == day(12, 9, 2006))
        #expect(engine.window(of: queries[1]).start == day(10, 1))
        #expect(engine.window(of: queries[2]).start == day(11, 3))
        #expect(engine.window(of: queries[3]).start == day(11, 1))
        #expect(engine.run(queries[4], data: data()).compare == nil)
    }
    
    @Test func presetsFollowTodayAndOverrideDates() {
        let lastMonth = engine.run(SearchQuery(kinds: [.spending], from: "2026-01-01", to: "2026-01-31", preset: .lastMonth), data: data())
        #expect(lastMonth.main.from == day(11, 1))
        #expect(lastMonth.main.to == day(11, 30))
        #expect(lastMonth.main.total == 120)
        
        let thisMonth = engine.run(
            SearchQuery(intent: .compare, kinds: [.spending], compareFrom: "2026-01-01", compareTo: "2026-01-31", preset: .thisMonth),
            data: data()
        )
        #expect(thisMonth.main.total == 25)
        #expect(thisMonth.compare?.from == day(11, 1))
        #expect(thisMonth.compare?.to == day(11, 9))
        
        let nextYear = SearchEngine(calendar: calendar, today: day(1, 15, 2027))
        #expect(nextYear.window(of: SearchQuery(preset: .thisYear)).start == day(1, 1, 2027))
        #expect(nextYear.window(of: SearchQuery(preset: .lastThreeMonths)).start == day(11, 1))
    }
    
    // MARK: - Ranking
    
    @Test func chargesOfOnePaymentAreOneEntryBesideASinglePurchase() {
        let laptop = spend(4_200, on: day(3, 14), category: nil, note: "Laptop")
        let data = data(adding: [laptop], payments: [rent])
        let largest = engine.run(SearchQuery(sort: .largest), data: data)
        let smallest = engine.run(SearchQuery(kinds: [.expense], sort: .smallest), data: data)
        
        #expect(largest.entries.map(\.record.name) == ["Laptop", "Rent", "Nikora", "Bolt", "Café Étoile", "Yandex Go"])
        #expect(largest.entries[1].record.chargeDay == "2026-06-10")
        #expect(largest.entries[1].record.base == 950)
        #expect(largest.entries.map(\.times) == [1, 11, 1, 1, 1, 1])
        #expect(largest.entries[1].total == 9_750)
        #expect(largest.groups.isEmpty)
        #expect(smallest.entries.map(\.record.chargeDay) == ["2026-07-10"])
    }
    
    @Test func latestAndFirstKeepEveryChargeAndBothSides() {
        let query = SearchQuery(from: "2026-11-01", to: "2026-12-09", sort: .newest)
        var oldest = query
        oldest.sort = .oldest
        let names = ["Netflix", "Café Étoile", "Yandex Go", "Salary", "Nikora", "Bolt", "Netflix"]
        
        #expect(engine.run(query, data: data()).entries.map(\.record.name) == names)
        #expect(engine.run(oldest, data: data()).entries.map(\.record.name) == names.reversed())
        #expect(engine.run(query, data: data()).entries.allSatisfy { $0.times == 1 })
    }
    
    @Test func recordsWithoutARateRankLast() {
        let result = engine.run(
            SearchQuery(kinds: [.spending], sort: .smallest),
            data: data(currency: CurrencySnapshot(baseCode: "GEL", rates: nil))
        )
        
        #expect(result.entries.map(\.record.name) == ["Yandex Go", "Bolt", "Nikora", "Café Étoile"])
    }
    
    @Test func frequentCountsPlacesOfOneOffRecordsOnly() {
        let again = [spend(30, on: day(11, 22), category: taxi, note: "bolt"), spend(31, on: day(11, 23), category: taxi, note: "Bolt")]
        let result = engine.run(SearchQuery(sort: .frequent), data: data(adding: again))
        
        #expect(result.groups.map(\.id) == ["bolt", "nikora", "cafeetoile", "yandexgo"])
        #expect(result.groups.map(\.count) == [3, 1, 1, 1])
        #expect(result.entries.isEmpty)
        #expect(!result.main.records.contains { $0.chargeDay != nil })
    }
    
    @Test func sortedGroupsFollowTheOrder() {
        let places = { (sort: SearchSort) in engine.run(SearchQuery(kinds: [.spending], sort: sort, group: .place), data: data()).groups.map(\.total) }
        let months = { (sort: SearchSort) in engine.run(SearchQuery(kinds: [.spending], sort: sort, group: .month), data: data()).groups.map(\.total) }
        
        #expect(places(.largest) == [100, 20, 15, 10])
        #expect(places(.smallest) == [10, 15, 20, 100])
        #expect(months(.largest) == [120, 25])
        #expect(months(.newest) == [25, 120])
        #expect(months(.oldest) == [120, 25])
    }
    
    @Test func aPageSkipsFirstAndThenTakes() {
        #expect(SearchQuery(limit: 1, skip: 1).page(of: [1, 2, 3], upTo: 20) == [2])
        #expect(SearchQuery(skip: 1).page(of: [1, 2, 3], upTo: 20) == [2, 3])
        #expect(SearchQuery(limit: 9).page(of: [1, 2, 3], upTo: 2) == [1, 2])
        #expect(SearchQuery(limit: 1, skip: 5).page(of: [1, 2, 3], upTo: 20).isEmpty)
    }
    
    // MARK: - Weeks
    
    @Test func weeksAndWeekdaysStartWithTheirFirstDay() {
        var thursdays = calendar
        thursdays.firstWeekday = 5
        let engine = SearchEngine(calendar: thursdays, today: today)
        let weeks = engine.run(SearchQuery(kinds: [.spending], group: .week), data: data()).groups
        let weekdays = engine.run(SearchQuery(kinds: [.spending], group: .weekday), data: data()).groups
        
        #expect(weeks.map(\.start) == [day(11, 26), day(11, 19)])
        #expect(weeks.map(\.total) == [25, 120])
        #expect(weekdays.map(\.id) == ["6", "7", "3", "4"])
        #expect(weekdays.map(\.total) == [20, 100, 10, 15])
    }
    
    // MARK: - Filters
    
    @Test func exceptTurnsOnlyTheSubjectAround() {
        let result = engine.run(SearchQuery(kinds: [.spending], categoryIDs: [taxi], words: ["nikora"], except: true, maxAmount: 50), data: data())
        let payments = engine.run(SearchQuery(kinds: [.spending, .subscription], paymentIDs: [netflixID], except: true), data: data())
        
        #expect(result.main.records.map(\.name) == ["Café Étoile"])
        #expect(payments.main.records.count == 4)
        #expect(!payments.main.records.contains { $0.name == "Netflix" })
    }
    
    @Test func aNamedPaymentStandsBesideCategoriesAndWordsThatNarrowEachOther() {
        let dinner = spend(60, on: day(12, 4), category: food, note: "Bolt")
        let found = { (query: SearchQuery) in engine.run(query, data: data(adding: [dinner])).main.records.map(\.name) }
        
        #expect(found(SearchQuery(categoryIDs: [food], paymentIDs: [netflixID], from: "2026-12-01")) == ["Netflix", "Bolt", "Café Étoile"])
        #expect(found(SearchQuery(paymentIDs: [netflixID], words: ["bolt"], from: "2026-12-01")) == ["Netflix", "Bolt"])
        #expect(found(SearchQuery(categoryIDs: [taxi], words: ["bolt"], from: "2026-11-01")) == ["Bolt"])
        #expect(found(SearchQuery(categoryIDs: [food], words: ["bolt"], from: "2026-11-01")) == ["Bolt"])
        #expect(found(SearchQuery(categoryIDs: [taxi], words: ["nikora"], from: "2026-11-01")).isEmpty)
        #expect(found(SearchQuery(categoryIDs: [taxi], paymentIDs: [netflixID], words: ["bolt"], from: "2026-11-01")) == ["Netflix", "Bolt", "Netflix"])
    }
    
    @Test func aWordIsLookedForFromTheStartOfAWord() {
        let trip = [
            spend(70, on: day(12, 6), category: nil, note: "Barcelona"),
            spend(30, on: day(12, 7), category: nil, note: "Wine Bar"),
            spend(20, on: day(12, 8), category: nil, note: "Taxi 24")
        ]
        let found = { (word: String) in
            engine.run(SearchQuery(words: [word], from: "2026-12-01"), data: data(adding: trip, categoryNames: [food: "Restaurants"])).main.records.map(\.name)
        }
        
        #expect(found("bar") == ["Wine Bar"])
        #expect(found("barcel") == ["Barcelona"])
        #expect(found("taxi") == ["Taxi 24"])
        #expect(found("rant").isEmpty)
        #expect(found("restaurant") == ["Café Étoile"])
    }
    
    @Test func anEmojiFindsOnlyTheRecordsWithIt() {
        let coffee = [
            spend(8, on: day(12, 6), category: nil, note: "Coffee ☕"),
            spend(9, on: day(12, 7), category: nil, note: "☕️")
        ]
        let found = engine.run(SearchQuery(words: ["☕️"]), data: data(adding: coffee)).main.records
        
        #expect(found.map(\.name) == ["☕️", "Coffee ☕"])
        #expect(engine.run(SearchQuery(words: ["🍕"]), data: data(adding: coffee)).main.records.isEmpty)
    }
    
    @Test func wordsAlsoMatchTheCategoryAndThePurposeOfAPayment() {
        var movies = netflix
        movies.purpose = "Movies & shows"
        let data = data(payments: [movies], categoryNames: [food: "Groceries", taxi: "Taxi"])
        
        #expect(engine.run(SearchQuery(words: ["grocer"]), data: data).main.records.map(\.name) == ["Café Étoile", "Nikora"])
        #expect(engine.run(SearchQuery(words: ["movies"], from: "2026-11-01"), data: data).main.records.map(\.name) == ["Netflix", "Netflix"])
    }
    
    @Test func limitsInAnotherCurrencyCheckTheTypedAmountFirst() {
        let charges = engine.run(SearchQuery(kinds: [.subscription], minAmount: 15, currency: "USD"), data: data())
        let spends = engine.run(SearchQuery(kinds: [.spending], minAmount: 37, currency: "USD"), data: data())
        let unknown = engine.run(
            SearchQuery(kinds: [.spending, .subscription], minAmount: 15, currency: "USD"),
            data: data(currency: CurrencySnapshot(baseCode: "GEL", rates: nil))
        )
        
        #expect(charges.main.records.compactMap(\.chargeDay) == ["2026-12-05", "2026-10-05"])
        #expect(spends.main.records.map(\.name) == ["Nikora"])
        #expect(unknown.main.records.compactMap(\.chargeDay) == ["2026-12-05", "2026-10-05"])
    }
    
    @Test func aRecordWithoutARateIsOnNeitherSideOfALimitInAnotherCurrency() {
        let unrated = CurrencySnapshot(baseCode: "GEL", rates: nil)
        let sums = [5, 500].map { Spend(kind: .spending, amount: $0, currencyCode: "USD", day: day(12, 3), note: "Hotel") }
        let found = { (query: SearchQuery) in engine.run(query, data: data(adding: sums, currency: unrated)).main.records }
        
        #expect(found(SearchQuery(kinds: [.spending], words: ["hotel"], minAmount: 50)).isEmpty)
        #expect(found(SearchQuery(kinds: [.spending], words: ["hotel"], maxAmount: 50)).isEmpty)
        #expect(found(SearchQuery(kinds: [.spending], words: ["hotel"], minAmount: 50, currency: "USD")).map(\.amount) == [500])
        #expect(found(SearchQuery(kinds: [.spending], words: ["hotel"], maxAmount: 50, currency: "USD")).map(\.amount) == [5])
        #expect(found(SearchQuery(kinds: [.spending], words: ["hotel"])).allSatisfy { $0.base == nil })
        #expect(found(SearchQuery(kinds: [.spending], words: ["hotel"])).count == 2)
    }
    
    @Test func anOpenBeginningReachesTheFirstRecord() {
        let old = spend(1, on: day(2, 3, 2019), category: food, note: "Old")
        
        #expect(engine.run(SearchQuery(kinds: [.spending], to: "2026-11-20"), data: data(adding: [old])).main.records.map(\.name) == ["Bolt", "Old"])
    }
    
    @Test func missingRatesAreFlaggedNotCountedAsZero() {
        let result = engine.run(
            SearchQuery(kinds: [.spending], from: "2026-12-01", to: "2026-12-09"),
            data: data(currency: CurrencySnapshot(baseCode: "GEL", rates: nil))
        )
        #expect(result.main.records.contains { $0.base == nil })
        #expect(result.main.total == 10)
    }
    
    @Test func queriesKeepAmountsAsDecimalStringsAndDecodeLeniently() throws {
        let query = SearchQuery(
            intent: .compare,
            kinds: [.spending, .subscription],
            categoryIDs: [taxi],
            words: ["кафе"],
            except: true,
            from: "2026-11-01",
            minAmount: Decimal(string: "12.50"),
            currency: "USD",
            toCurrency: "EUR",
            sort: .largest,
            limit: 5,
            skip: 2,
            group: .place,
            preset: .lastMonth
        )
        let encoded = try JSONEncoder().encode(query)
        let text = String(decoding: encoded, as: UTF8.self)
        
        #expect(text.contains(#""minAmount":"12.5""#))
        #expect(!text.contains("maxAmount"))
        #expect(try JSONDecoder().decode(SearchQuery.self, from: encoded) == query)
        
        let odd = Data(#"{"intent":"guess","kinds":["spending","alien"],"group":"weird","minAmount":"7.25","preset":"someday","sort":"odd","limit":"many"}"#.utf8)
        #expect(try JSONDecoder().decode(SearchQuery.self, from: odd) == SearchQuery(kinds: [.spending], minAmount: Decimal(string: "7.25")))
    }
}
