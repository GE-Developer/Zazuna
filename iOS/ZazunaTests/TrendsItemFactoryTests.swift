//
//  TrendsItemFactoryTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
struct TrendsItemFactoryTests {
    private let formatter = CashflowFormatter(calendar: Fixture.calendar, locale: Locale(identifier: "ru_RU"))
    private let cafe = PaymentCategory(customName: "Кафе", kind: .spending, sortOrder: 0)
    private let food = PaymentCategory(customName: "Продукты", kind: .spending, sortOrder: 1)
    private let incomes = (0..<13).map { PaymentCategory(customName: "Доход \($0)", kind: .income, sortOrder: $0) }
    private let today = Fixture.day("2026-11-27")
    
    private var factory: TrendsItemFactory {
        TrendsItemFactory(code: "RUB", categories: [cafe, food] + incomes, formatter: formatter)
    }
    
    private func key(_ kind: CategoryKind, _ category: PaymentCategory? = nil) -> FlowKey {
        FlowKey(kind: kind, categoryID: category?.id)
    }
    
    private func month(_ day: String, _ amounts: [FlowKey: Decimal]) -> FlowMonth {
        var month = FlowMonth(start: Fixture.day(day))
        month.amounts = amounts
        month.outgoing = CostSummary(amount: amounts.filter { $0.key.kind != .income }.values.reduce(0, +))
        month.income = CostSummary(amount: amounts.filter { $0.key.kind == .income }.values.reduce(0, +))
        return month
    }
    
    private var spending: [FlowMonth] {
        [
            month("2026-10-01", [key(.spending, cafe): 300, key(.spending, food): 100, key(.expense): 450, key(.subscription): 50]),
            month("2026-11-01", [key(.spending, cafe): 200, key(.income, incomes[0]): 1_000])
        ]
    }
    
    private func content(
        _ months: [FlowMonth],
        lockedCount: Int = 0,
        selection: String? = nil,
        side: CashflowSide = .outflow,
        focusID: String? = nil,
        selectedKey: FlowKey? = nil
    ) -> TrendsContent {
        factory.content(
            of: months,
            lockedCount: lockedCount,
            selection: selection.map(Fixture.day),
            side: side,
            focusID: focusID,
            selectedKey: selectedKey,
            today: today
        )
    }
    
    @Test func expensesAreSplitByKindAndListEveryCategoryWithItsKind() throws {
        let result = content(spending)
        
        #expect(result.shares.map(\.id) == ["spending", "expense", "subscription"])
        #expect(result.shares.map(\.amount) == [600, 450, 50])
        #expect(result.rows.map(\.key) == [key(.spending, cafe), key(.expense), key(.spending, food), key(.subscription)])
        #expect(result.rows.first?.subtitle == PaymentsSegment.spends.title)
        #expect(result.rows.first?.percent == PercentFormatter(locale: Locale(identifier: "ru_RU")).percent(500.0 / 1_100))
    }
    
    @Test func focusedKindKeepsOnlyItsCategoriesAndItsBars() throws {
        let result = content(spending, focusID: "spending")
        
        #expect(result.rows.map(\.key) == [key(.spending, cafe), key(.spending, food)])
        #expect(result.values.map(\.id) == ["focus"])
        #expect(result.values.first?.isClearable == true)
        #expect(result.values.first?.amount == formatter.plain(600, code: "RUB"))
        #expect(result.chart.bars.map(\.value) == [400, 200])
    }
    
    @Test func tappedCategoryBecomesTheFocusUntilItLeavesTheWindow() throws {
        let shares = factory.shares(of: spending[...], side: .outflow)
        let selected = try #require(factory.focus(in: spending[...], side: .outflow, shares: shares, share: nil, selectedKey: key(.spending, cafe)))
        
        #expect(selected.keys == [key(.spending, cafe)])
        #expect(selected.title == "Кафе")
        #expect(factory.focus(in: spending[...], side: .outflow, shares: shares, share: nil, selectedKey: key(.income, incomes[1])) == nil)
        #expect(factory.focus(in: spending[...], side: .outflow, shares: shares, share: nil, selectedKey: nil) == nil)
        #expect(content(spending, selectedKey: key(.spending, cafe)).rows.first { $0.isSelected }?.key == key(.spending, cafe))
    }
    
    @Test func valuesShowIncomeWithPlusAndExpensesWithoutMinus() {
        let result = content(spending)
        
        #expect(result.values.map(\.id) == ["income", "outflow"])
        #expect(result.values.first?.amount == formatter.signed(1_000, code: "RUB"))
        #expect(result.values.last?.amount == formatter.plain(1_100, code: "RUB"))
    }
    
    @Test func tappedMonthMeasuresOnlyThatMonth() {
        let result = content(spending, selection: "2026-10-01")
        
        #expect(result.values.last?.amount == formatter.plain(900, code: "RUB"))
        #expect(result.values.first?.amount == formatter.signed(0, code: "RUB"))
        #expect(result.shares.map(\.amount) == [400, 450, 50])
        #expect(result.chart.selection == Fixture.day("2026-10-01"))
    }
    
    @Test func lockedMonthsNeverReachTheNumbers() {
        let result = content(spending, lockedCount: 1)
        
        #expect(result.values.last?.amount == formatter.plain(200, code: "RUB"))
        #expect(result.shares.map(\.id) == ["spending"])
        #expect(result.chart.lockedMonths == Fixture.days("2026-10-01"))
        #expect(result.chart.income.first == .some(nil))
        #expect(result.chart.outflow.first == .some(nil))
        #expect(content(spending, lockedCount: 1, selection: "2026-10-01").values.last?.amount == formatter.plain(200, code: "RUB"))
    }
    
    @Test func incomeRowsTakeTheColourOfTheirSegment() throws {
        let amounts = Dictionary(uniqueKeysWithValues: incomes.enumerated().map { (key(.income, $1), Decimal(1_300 - $0 * 100)) })
        let months = [month("2026-11-01", amounts)]
        let result = content(months, side: .income)
        let other = try #require(result.shares.last)
        let filtered = content(months, side: .income, focusID: other.id)
        
        #expect(result.shares.count == ShareColor.paletteSize && other.isOther)
        #expect(result.rows.map(\.title) == incomes.map(\.title))
        #expect(result.rows.prefix(11).map(\.color) == result.shares.prefix(11).map(\.color))
        #expect(result.rows.suffix(2).allSatisfy { $0.color == .category(index: nil) })
        #expect(result.rows.allSatisfy { $0.isIncome })
        #expect(filtered.rows.map(\.title) == incomes.suffix(2).map(\.title))
    }
    
    @Test func summarySpeaksOfIncomeAndExpenses() {
        let result = content(spending)
        let expected = String(
            format: L10n("Trends.summary"),
            formatter.plain(1_000, code: "RUB").full,
            formatter.plain(1_100, code: "RUB").full
        )
        
        #expect(result.summary == expected)
        #expect(result.chart.spoken.count == 2)
    }
}

@MainActor
struct TrendsLinkTests {
    @Test func paymentsLinkRoundTrips() throws {
        let url = try #require(DeepLink.payments.url)
        
        #expect(url.absoluteString == "zazuna://payments")
        #expect(DeepLink(url) == .payments)
    }
    
    @Test func ledgerPresenceIsKnownWithoutReadingAmounts() throws {
        let stack = CoreDataStack(storeURL: URL(fileURLWithPath: "/dev/null"))
        let assets = AssetStore(stack: stack)
        let entries = AssetEntryStore(stack: stack, assetStore: assets)
        let flat = Asset(name: "Квартира", amount: 1_000_000, currencyCode: "RUB", category: .realEstate)
        let entry = Fixture.entry(.income, 40_000, on: "2026-11-10", category: .rent, assetID: flat.id)
        
        #expect(!entries.hasEntries)
        
        try assets.save(flat)
        try entries.save(entry)
        #expect(entries.hasEntries)
        
        try entries.delete(entry)
        #expect(!entries.hasEntries)
    }
}

@MainActor
struct TrendsWindowContentTests {
    private let calculator = CashflowCalculator(calendar: Fixture.calendar)
    private let formatter = CashflowFormatter(calendar: Fixture.calendar, locale: Locale(identifier: "ru_RU"))
    private let today = Fixture.day("2026-11-27")
    private let cafe = PaymentCategory(customName: "Кафе", kind: .spending, sortOrder: 0)
    private let food = PaymentCategory(customName: "Продукты", kind: .spending, sortOrder: 1)
    private let music = PaymentCategory(customName: "Музыка", kind: .subscription, sortOrder: 0)
    private let salary = PaymentCategory(customName: "Зарплата", kind: .income, sortOrder: 0)
    private let gifts = PaymentCategory(customName: "Подарки", kind: .income, sortOrder: 1)
    
    private var categories: [PaymentCategory] {
        [cafe, food, music, salary, gifts]
    }
    
    private var current: Int {
        calculator.number(of: today)
    }
    
    private var factory: TrendsItemFactory {
        TrendsItemFactory(code: "RUB", categories: categories, formatter: formatter)
    }
    
    private func history(extraSpends: [Spend] = []) -> [FlowMonth] {
        var subscription = Fixture.payment(name: "Музыка", kind: .subscription, amount: 1_000, first: "2025-11-10")
        subscription.createdAt = Fixture.day("2025-11-01")
        subscription.categoryID = music.id
        var bill = Fixture.payment(name: "Страховка", kind: .expense, amount: 5_000, cycle: .quarterly, first: "2025-12-15")
        bill.createdAt = Fixture.day("2025-11-01")
        let monthStarts = (0..<13).map { Fixture.calendar.date(byAdding: .month, value: $0, to: Fixture.day("2025-11-01"))! }
        let spends = monthStarts.enumerated().flatMap { index, start in
            [
                Fixture.record(.spending, Decimal(100 * (index + 1)), on: Fixture.calendar.dayString(from: start.addingTimeInterval(86_400 * 2)), categoryID: cafe.id),
                Fixture.record(.spending, 50, on: Fixture.calendar.dayString(from: start.addingTimeInterval(86_400 * 9)), categoryID: index.isMultiple(of: 2) ? food.id : nil)
            ]
        }
        let incomes = monthStarts.enumerated().flatMap { index, start in
            [
                Fixture.record(.income, 50_000, on: Fixture.calendar.dayString(from: start.addingTimeInterval(86_400 * 4)), categoryID: salary.id),
                Fixture.record(.income, Decimal(10 * index), on: Fixture.calendar.dayString(from: start.addingTimeInterval(86_400 * 6)), categoryID: index > 6 ? gifts.id : nil)
            ]
        }
        
        return calculator.months(
            payments: [subscription, bill],
            spends: spends + extraSpends,
            incomes: incomes,
            categories: categories,
            today: today,
            baseCode: "RUB",
            convert: Fixture.sameCurrency
        )
    }
    
    private func content(
        _ history: [FlowMonth],
        range: CashflowRange = .year,
        page: Int = 0,
        isPremium: Bool = false,
        selection: Date? = nil,
        side: CashflowSide = .outflow,
        focusID: String? = nil
    ) -> (shown: [FlowMonth], locked: Int, content: TrendsContent) {
        let span = calculator.span(of: range, custom: MonthSpan(first: current, last: current), page: page, current: current)
        let locked = calculator.lockedSpan(of: span, current: current, isPremium: isPremium)?.count ?? 0
        let shown = calculator.months(in: span, of: history)
        let result = factory.content(of: shown, lockedCount: locked, selection: selection, side: side, focusID: focusID, selectedKey: nil, today: today)
        return (shown, locked, result)
    }
    
    private func sum(_ months: ArraySlice<FlowMonth>, _ value: (FlowMonth) -> Decimal) -> Decimal {
        months.reduce(0) { $0 + value($1) }
    }
    
    @Test func yearWithoutPremiumCountsOnlyTheLastSixMonthsEverywhere() throws {
        let (shown, locked, result) = content(history())
        let open = shown.dropFirst(locked)
        let income = sum(open) { $0.income.amount }
        let outflow = sum(open) { $0.outgoing.amount }
        let subscriptions = Decimal(6 * 1_000)
        let bills = Decimal(2 * 5_000)
        let period = formatter.period(from: Fixture.day("2026-06-01"), to: Fixture.day("2026-11-01"))
        let spoken = String(format: L10n("Trends.summary"), formatter.plain(income, code: "RUB").full, formatter.plain(outflow, code: "RUB").full)
        
        #expect(locked == 6)
        #expect(open.first?.start == Fixture.day("2026-06-01"))
        let shownSubscriptions = sum(open) { $0.amount { $0.kind == .subscription } }
        let shownBills = sum(open) { $0.amount { $0.kind == .expense } }
        #expect(shownSubscriptions == subscriptions)
        #expect(shownBills == bills)
        #expect(result.values.map(\.amount) == [formatter.signed(income, code: "RUB"), formatter.plain(outflow, code: "RUB")])
        #expect(result.shares.reduce(0) { $0 + $1.amount } == outflow)
        #expect(result.chart.income.prefix(6).allSatisfy { $0 == nil })
        #expect(result.chart.outflow.prefix(6).allSatisfy { $0 == nil })
        #expect(result.chart.income.suffix(6) == open.map { Optional($0.income.amount.double) })
        #expect(result.chart.lockedMonths == shown.prefix(6).map(\.start))
        #expect(result.chart.bars.filter { $0.color == nil }.count == 12)
        #expect(result.chart.spoken.prefix(6).allSatisfy { $0 == L10n("Trends.premium") })
        #expect(result.summary == "\(period), \(spoken)")
    }
    
    @Test func hugeAmountInALockedMonthChangesNothingOnScreen() {
        let calm = content(history()).content
        let loud = content(history(extraSpends: [Fixture.record(.spending, 90_000_000, on: "2026-01-15", categoryID: food.id)])).content
        
        #expect(loud.chart.top == calm.chart.top)
        #expect(loud.chart.ticks == calm.chart.ticks)
        #expect(loud.chart.bars == calm.chart.bars)
        #expect(loud.values == calm.values)
        #expect(loud.shares == calm.shares)
        #expect(loud.rows == calm.rows)
        #expect(loud.omitted == calm.omitted)
        #expect(loud.summary == calm.summary)
    }
    
    @Test func lockedYearSaysWhichMonthsItsTotalsCover() {
        let locked = content(history()).content
        let full = content(history(), isPremium: true).content
        let tapped = content(history(), selection: Fixture.day("2026-09-01")).content
        let period = L10n("\(6) Trends.tile.months")
        
        #expect(locked.values.map(\.period) == [period, period])
        #expect(full.values.allSatisfy { $0.period == nil })
        #expect(tapped.values.allSatisfy { $0.period == nil })
        #expect(locked.summary.hasPrefix(formatter.period(from: Fixture.day("2026-06-01"), to: Fixture.day("2026-11-01"))))
        #expect(!full.summary.hasPrefix(formatter.period(from: Fixture.day("2025-12-01"), to: Fixture.day("2026-11-01"))))
    }
    
    @Test func missingRatesOfLockedMonthsAreNotMentioned() {
        var locked = FlowMonth(start: Fixture.day("2026-05-01"))
        locked.excluded = [UUID()]
        locked.unpriced = [UUID()]
        var open = FlowMonth(start: Fixture.day("2026-06-01"))
        open.outgoing = CostSummary(amount: 10)
        open.amounts = [FlowKey(kind: .spending, categoryID: nil): 10]
        let result = factory.content(of: [locked, open], lockedCount: 1, selection: nil, side: .outflow, focusID: nil, selectedKey: nil, today: today)
        
        #expect(result.omitted == CostSummary())
    }
    
    @Test func wholeWindowLockedShowsPlaceholdersAndNoNumbers() {
        let data = history()
        let span = MonthSpan(first: current - 17, last: current - 12)
        let locked = calculator.lockedSpan(of: span, current: current, isPremium: false)?.count ?? 0
        let result = factory.content(of: calculator.months(in: span, of: data), lockedCount: locked, selection: nil, side: .outflow, focusID: nil, selectedKey: nil, today: today)
        
        #expect(locked == 6)
        #expect(result.isLocked)
        #expect(result.shares.isEmpty)
        #expect(result.rows.isEmpty)
        #expect(result.values.isEmpty)
        #expect(result.summary == L10n("Trends.closed"))
        #expect(!result.chart.isEmpty)
        #expect(result.chart.ticks.isEmpty)
        #expect(result.chart.bars.allSatisfy { $0.color == nil })
    }
    
    @Test func selectionOutsideTheWindowIsNotDrawn() {
        let result = content(history(), range: .quarter, isPremium: true, selection: Fixture.day("2026-08-01")).content
        let whole = content(history(), range: .quarter, isPremium: true).content
        
        #expect(result.chart.selection == nil)
        #expect(result.values == whole.values)
    }
    
    @Test(arguments: [CashflowRange.quarter, .halfYear, .year], [0, 1, 2])
    func kindsCategoriesAndRowsAddUpToTheTotals(range: CashflowRange, page: Int) {
        let data = history()
        
        for side in CashflowSide.allCases {
            let (shown, locked, result) = content(data, range: range, page: page, isPremium: true, side: side)
            let open = shown.dropFirst(locked)
            let total = side == .income ? sum(open) { $0.income.amount } : sum(open) { $0.outgoing.amount }
            let keys = Set(open.flatMap(\.amounts.keys)).filter { side == .income ? $0.kind == .income : $0.kind != .income }
            
            #expect(result.shares.reduce(0) { $0 + $1.amount } == total, "\(range) \(page) \(side)")
            #expect(result.shares.isEmpty || result.shares.reduce(0) { $0 + $1.percent } == 100)
            #expect(Set(result.rows.map(\.key)) == keys, "\(range) \(page) \(side)")
            let rowsTotal = result.rows.reduce(Decimal(0)) { partial, row in partial + sum(open) { $0.amounts[row.key, default: 0] } }
            #expect(rowsTotal == total)
        }
    }
    
    @Test func tappedMonthShowsExactlyThatMonthOfTheHistory() throws {
        let data = history()
        let september = Fixture.day("2026-09-01")
        let month = try #require(data.first { $0.start == september })
        let result = content(data, selection: september).content
        
        #expect(result.values.map(\.amount) == [formatter.signed(month.income.amount, code: "RUB"), formatter.plain(month.outgoing.amount, code: "RUB")])
        #expect(result.shares.reduce(0) { $0 + $1.amount } == month.outgoing.amount)
        #expect(result.chart.selection == september)
    }
    
    @Test func focusedKindShowsItsOwnBarsAndTotal() {
        let data = history()
        let (shown, locked, result) = content(data, range: .halfYear, isPremium: true, focusID: CategoryKind.expense.rawValue)
        let open = shown.dropFirst(locked)
        let bills = open.map { $0.amount { $0.kind == .expense } }
        
        #expect(result.chart.bars.map(\.value) == bills.map(\.double))
        #expect(result.values.map(\.amount) == [formatter.plain(bills.reduce(0, +), code: "RUB")])
        #expect(result.rows.allSatisfy { $0.key.kind == .expense })
    }
    
    @Test func focusOnOtherIncomeCoversMergedAndUncategorisedIncome() throws {
        let extra = (0..<13).map { PaymentCategory(customName: "Доход \($0)", kind: .income, sortOrder: $0 + 2) }
        let factory = TrendsItemFactory(code: "RUB", categories: categories + extra, formatter: formatter)
        var month = FlowMonth(start: Fixture.day("2026-11-01"))
        let amounts = (0..<11).map { Decimal(1_100 - $0 * 50) } + [50, 40]
        month.amounts = Dictionary(uniqueKeysWithValues: zip(extra, amounts).map { (FlowKey(kind: .income, categoryID: $0.id), $1) })
        month.amounts[FlowKey(kind: .income, categoryID: nil)] = 30
        month.income = CostSummary(amount: month.amounts.values.reduce(0, +))
        
        let plain = factory.content(of: [month], lockedCount: 0, selection: nil, side: .income, focusID: nil, selectedKey: nil, today: today)
        let other = try #require(plain.shares.first { $0.isOther })
        let focused = factory.content(of: [month], lockedCount: 0, selection: nil, side: .income, focusID: CostShare.otherID, selectedKey: nil, today: today)
        
        #expect(plain.shares.count == ShareColor.paletteSize)
        #expect(other.amount == 120)
        #expect(focused.values.map(\.amount) == [formatter.signed(120, code: "RUB")])
        #expect(Set(focused.rows.map(\.key.categoryID)) == [extra[11].id, extra[12].id, nil])
        #expect(focused.chart.bars.map(\.value) == [120])
    }
    
    @Test(.enabled(if: !UserDefaults.standard.bool(forKey: AppStorageKey.isPremium.key)))
    func lockedPaymentsStayOutOfTheDynamics() throws {
        let stack = CoreDataStack(storeURL: URL(fileURLWithPath: "/dev/null"))
        let store = PaymentStore(stack: stack)
        
        for (index, name) in ["Первый", "Второй", "Третий"].enumerated() {
            var payment = Fixture.payment(name: name, amount: Decimal(100 * (index + 1)), first: "2026-11-02")
            payment.createdAt = Fixture.day("2026-10-0\(index + 1)")
            try store.save(payment)
        }
        
        let months = calculator.months(payments: store.payments, spends: [], incomes: [], categories: [], today: today, baseCode: "RUB", convert: Fixture.sameCurrency)
        let open: Decimal = 300
        
        #expect(store.lockedPayments.map(\.name) == ["Третий"])
        #expect(months.last?.outgoing.amount == open)
    }
}
