//
//  CashflowChartTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
struct CashflowChartFactoryTests {
    private let formatter = CashflowFormatter(calendar: Fixture.calendar, locale: Locale(identifier: "ru_RU"))
    
    private var factory: CashflowChartFactory {
        CashflowChartFactory(formatter: formatter)
    }
    
    @Test func everyMonthHasAnAxisSlotIncludingTheLastOne() {
        let months = (0..<6).compactMap { Fixture.calendar.date(byAdding: .month, value: $0, to: Fixture.day("2026-06-01")) }.map { FlowMonth(start: $0) }
        let chart = factory.chart(of: months, lockedCount: 0, focus: nil, selection: nil, spoken: { _ in "" }, lockedText: "", today: Fixture.day("2026-11-28"))
        
        #expect(chart.axisMonths == months.map(\.start) + Fixture.days("2026-12-01"))
        #expect(Set(chart.labels.map(\.month)).isSubset(of: Set(chart.axisMonths)))
        #expect(chart.labels.last?.month == Fixture.day("2026-11-01"))
    }
    private let today = Fixture.day("2026-11-27")
    
    private func months(_ values: [(income: Decimal, outflow: Decimal)], last: String = "2026-11-01") -> [FlowMonth] {
        values.enumerated().map { index, value in
            var month = FlowMonth(start: Fixture.calendar.date(byAdding: .month, value: index - values.count + 1, to: Fixture.day(last))!)
            month.income = CostSummary(amount: value.income)
            month.outgoing = CostSummary(amount: value.outflow)
            return month
        }
    }
    
    private func lockedTitle(from first: String, to last: String, count: Int) -> String {
        formatter.lockedPeriod(from: Fixture.day(first), to: Fixture.day(last), count: count)
    }
    
    private func chart(_ months: [FlowMonth], lockedCount: Int = 0, focus: FlowFocus? = nil) -> CashflowChartData {
        factory.chart(of: months, lockedCount: lockedCount, focus: focus, selection: nil, spoken: { _ in "" }, lockedText: "Premium", today: today)
    }
    
    @Test func everyMonthIsAPairOfIncomeAndExpenses() {
        let data = chart(months([(100, 80), (0, 50), (70, 0)]))
        
        #expect(data.bars.count == 6)
        #expect(data.bars.map(\.group) == ["income", "outflow", "income", "outflow", "income", "outflow"])
        #expect(data.bars.map(\.value) == [100, 80, 0, 50, 70, 0])
        #expect(data.bars.map(\.color) == [.income, .outflow, .income, .outflow, .income, .outflow])
        #expect(Set(data.bars.map(\.id)).count == 6)
        #expect(!data.isEmpty)
    }
    
    @Test func focusDrawsOneBarPerMonthInItsColour() {
        let key = FlowKey(kind: .spending, categoryID: nil)
        var month = FlowMonth(start: Fixture.day("2026-11-01"))
        month.amounts = [key: 40, FlowKey(kind: .expense, categoryID: nil): 60]
        let data = chart([month], focus: FlowFocus(title: "Кафе", color: .category(index: 3), keys: [key]))
        
        #expect(data.bars.map(\.value) == [40])
        #expect(data.bars.map(\.color) == [.category(index: 3)])
    }
    
    @Test func lockedMonthsAreGreyPlaceholdersThatDoNotLeakAmounts() {
        let data = chart(months([(999_999, 999_999), (100, 80)]), lockedCount: 1)
        let placeholders = data.bars.filter { $0.color == nil }
        
        #expect(placeholders.count == 2)
        #expect(placeholders.allSatisfy { $0.value < data.top && $0.month == Fixture.day("2026-10-01") })
        #expect(data.top < 999_999)
        #expect(data.lockedMonths == Fixture.days("2026-10-01"))
        #expect(data.lockedTitle == lockedTitle(from: "2026-10-01", to: "2026-10-01", count: 1))
        #expect(data.income == [nil, 100])
        #expect(data.spoken.first == "Premium")
    }
    
    @Test func yearShowsEveryOtherMonthEndingWithTheLastOne() {
        let data = chart(months(Array(repeating: (1, 1), count: 12)))
        let short = chart(months(Array(repeating: (1, 1), count: 6)))
        
        #expect(data.labels.count == 6)
        #expect(data.labels.last?.month == Fixture.day("2026-11-01"))
        #expect(data.labels.first?.month == Fixture.day("2026-01-01"))
        #expect(short.labels.count == 6)
    }
    
    @Test(arguments: [0.01, 0.5, 3.0, 999.0, 96_400.0, 1e9, 1.2e13])
    func scaleIsARoundNumberJustAboveTheTallestBar(maximum: Double) {
        let top = factory.top(for: maximum)
        
        #expect(top >= maximum * 1.04)
        #expect(top <= maximum * 2.1)
    }
    
    @Test func emptyWindowSaysSoAndHasNoLabels() {
        let data = chart(months([(0, 0), (0, 0)]))
        
        #expect(data.isEmpty)
        #expect(data.ticks.isEmpty)
        #expect(data.top == 1)
    }
    
    @Test func everyMonthOfTwoYearsHasItsOwnSpokenName() {
        let months = (0..<24).map { index in
            var month = FlowMonth(start: Fixture.calendar.date(byAdding: .month, value: index, to: Fixture.day("2024-12-01"))!)
            month.income = CostSummary(amount: Decimal(index))
            return month
        }
        let data = factory.chart(of: months, lockedCount: 18, focus: nil, selection: nil, spoken: { _ in "open" }, lockedText: "Premium", today: today)
        
        #expect(data.names.count == 24)
        #expect(Set(data.names).count == 24)
        #expect(data.spoken == Array(repeating: "Premium", count: 18) + Array(repeating: "open", count: 6))
        #expect(data.income.compactMap(\.self) == (18..<24).map(Double.init))
        #expect(data.labels.count == 8)
    }
    
    @Test func longWindowsLabelEveryThirdMonthEndingWithTheLastOne() {
        let seventeen = chart(months(Array(repeating: (1, 1), count: 17)))
        let sixteen = chart(months(Array(repeating: (1, 1), count: 16)))
        
        #expect(seventeen.labels.count == 6)
        #expect(seventeen.labels.last?.month == Fixture.day("2026-11-01"))
        #expect(sixteen.labels.count == 8)
    }
    
    @Test func lockedCapsuleNamesTheYearsWhenTheyDiffer() {
        let year = chart(months(Array(repeating: (1, 1), count: 12)), lockedCount: 6)
        let twoYears = chart(months(Array(repeating: (1, 1), count: 24)), lockedCount: 18)
        let spring = chart(months(Array(repeating: (1, 1), count: 6), last: "2026-06-01"), lockedCount: 3)
        
        #expect(year.lockedTitle == lockedTitle(from: "2025-12-01", to: "2026-05-01", count: 6))
        #expect(twoYears.lockedTitle == lockedTitle(from: "2024-12-01", to: "2026-05-01", count: 18))
        #expect(spring.lockedTitle == lockedTitle(from: "2026-01-01", to: "2026-03-01", count: 3))
    }
    
    @Test func lockedMonthsLeaveRoomAboveTheBarsForTheCapsule() {
        let locked = chart(months([(0, 0), (90, 80)]), lockedCount: 1)
        let open = chart(months([(0, 0), (90, 80)]))
        
        #expect(locked.top >= 90 * 1.3)
        #expect(open.top < 90 * 1.3)
        #expect(locked.bars.filter { $0.color == nil }.allSatisfy { $0.value < locked.top * 0.7 })
    }
    
    @Test func focusedWindowDrawsOnePlaceholderPerLockedMonthAndOneSeries() {
        let key = FlowKey(kind: .spending, categoryID: nil)
        var window = months([(5, 5), (5, 5)])
        window[1].amounts = [key: 40]
        let data = chart(window, lockedCount: 1, focus: FlowFocus(title: "Кафе", color: .category(index: 3), keys: [key]))
        
        #expect(Set(data.bars.map(\.group)) == ["focus"])
        #expect(data.bars.count == 2)
        #expect(data.focused == [nil, 40])
        #expect(chart(window).focused == nil)
    }
}

@MainActor
struct CashflowFormatterTests {
    private let russian = CashflowFormatter(calendar: Fixture.calendar, locale: Locale(identifier: "ru_RU"))
    private let english = CashflowFormatter(calendar: Fixture.calendar, locale: Locale(identifier: "en_US"))
    
    private func name(_ day: String, in formatter: CashflowFormatter) -> String {
        SpendDateFormatter(calendar: formatter.calendar, locale: formatter.locale).monthName(Fixture.day(day), today: Fixture.day(day))
    }
    
    private func title(_ day: String, in formatter: CashflowFormatter) -> String {
        name(day, in: formatter).capitalizedFirst(with: formatter.locale)
    }
    
    private func shortName(_ day: String, in formatter: CashflowFormatter) -> String {
        formatter.shortMonth(Fixture.day(day))
    }
    
    private func shortTitle(_ day: String, in formatter: CashflowFormatter) -> String {
        shortName(day, in: formatter).capitalizedFirst(with: formatter.locale)
    }
    
    @Test func periodNamesTheYearOnce() {
        let november = name("2026-11-01", in: russian)
        
        #expect(november != title("2026-11-01", in: russian))
        #expect(russian.period(from: Fixture.day("2026-06-01"), to: Fixture.day("2026-11-01")) == "\(title("2026-06-01", in: russian)) – \(november)\u{00A0}2026")
        #expect(russian.period(from: Fixture.day("2025-12-01"), to: Fixture.day("2026-11-01")) == "\(title("2025-12-01", in: russian))\u{00A0}2025 – \(november)\u{00A0}2026")
        #expect(russian.period(from: Fixture.day("2026-11-01"), to: Fixture.day("2026-11-01")) == "\(title("2026-11-01", in: russian))\u{00A0}2026")
        #expect(english.period(from: Fixture.day("2026-06-01"), to: Fixture.day("2026-11-01")) == "\(name("2026-06-01", in: english)) – \(name("2026-11-01", in: english))\u{00A0}2026")
        #expect(russian.monthYear(Fixture.day("2026-08-01")) == "\(title("2026-08-01", in: russian)) 2026")
        #expect(russian.shortPeriod(from: Fixture.day("2025-12-01"), to: Fixture.day("2026-05-01")) == "\(shortTitle("2025-12-01", in: russian)) – \(shortName("2026-05-01", in: russian))")
    }
    
    @Test func amountsAreWholeAndSigned() {
        #expect(russian.signed(Decimal(string: "196090.6")!, code: "RUB").full == MoneyFormatter(locale: Locale(identifier: "ru_RU")).signedStrings(196_091, code: "RUB").full)
        #expect(russian.plain(Decimal(string: "10520.4")!, code: "RUB").full == MoneyFormatter(locale: Locale(identifier: "ru_RU")).roundedStrings(10_520, code: "RUB").full)
    }
    
    @Test func tinyShareIsNotShownAsZeroPercent() {
        let percent = PercentFormatter(locale: Locale(identifier: "ru_RU"))
        
        #expect(russian.percent(1, of: 1_000) == "<\(percent.percent(0.01))")
        #expect(russian.percent(0, of: 1_000) == percent.percent(0))
        #expect(russian.percent(250, of: 1_000) == percent.percent(0.25))
        #expect(russian.percent(5, of: 0) == percent.percent(0))
    }
    
    @Test func lockedCapsuleOfTwoYearsIsNotMistakenForHalfAYear() {
        let long = russian.lockedPeriod(from: Fixture.day("2024-12-01"), to: Fixture.day("2026-05-01"), count: 18)
        let short = russian.lockedPeriod(from: Fixture.day("2025-12-01"), to: Fixture.day("2026-05-01"), count: 6)
        
        #expect(long != short, "«\(long)» is the same text for 18 and 6 locked months")
        #expect(long == "\(shortTitle("2024-12-01", in: russian)) 2024 – \(shortName("2026-05-01", in: russian)) 2026")
        #expect(russian.lockedPeriod(from: Fixture.day("2025-01-01"), to: Fixture.day("2025-12-01"), count: 12) == "\(shortTitle("2025-01-01", in: russian)) 2025 – \(shortName("2025-12-01", in: russian)) 2025")
        #expect(russian.lockedPeriod(from: Fixture.day("2026-01-01"), to: Fixture.day("2026-03-01"), count: 3) == "\(shortTitle("2026-01-01", in: russian)) – \(shortName("2026-03-01", in: russian))")
        #expect(english.lockedPeriod(from: Fixture.day("2025-12-01"), to: Fixture.day("2026-05-01"), count: 6) == "\(shortTitle("2025-12-01", in: english)) 2025 – \(shortName("2026-05-01", in: english)) 2026")
    }
}

@MainActor
struct CashflowIsolationTests {
    private let stack = CoreDataStack(storeURL: URL(fileURLWithPath: "/dev/null"))
    private let calculator = CashflowCalculator(calendar: Fixture.calendar)
    private let spendCalculator = SpendCalculator()
    
    @Test func assetLedgerNeverReachesTheSeriesAndMonthsMatchTheStores() throws {
        let spends = SpendStore(stack: stack, kind: .spending)
        let incomes = SpendStore(stack: stack, kind: .income)
        let assets = AssetStore(stack: stack, purchases: Fixture.purchases())
        let entries = AssetEntryStore(stack: stack, assetStore: assets)
        try spends.save(Fixture.record(.spending, 300, on: "2026-09-30"))
        try spends.save(Fixture.record(.spending, 200, on: "2026-11-01"))
        try incomes.save(Fixture.record(.income, 5_000, on: "2026-11-03"))
        
        let months = {
            calculator.months(
                payments: [],
                spends: spends.allSpends(),
                incomes: incomes.allSpends(),
                categories: [],
                today: Fixture.day("2026-11-27"),
                baseCode: "RUB",
                convert: Fixture.sameCurrency
            )
        }
        let before = months()
        
        let flat = Asset(name: "Квартира", amount: 1_000_000, currencyCode: "RUB", category: .realEstate)
        try assets.save(flat)
        try entries.save(Fixture.entry(.income, 40_000, on: "2026-11-10", category: .rent, assetID: flat.id))
        try entries.save(Fixture.entry(.expense, 7_000, on: "2026-10-10", assetID: flat.id))
        
        #expect(months() == before)
        #expect(before.map(\.start) == Fixture.days("2026-09-01", "2026-10-01", "2026-11-01"))
        
        for month in before {
            #expect(month.outgoing == spendCalculator.summary(of: spends.spends(inMonthOf: month.start), baseCode: "RUB", convert: Fixture.sameCurrency))
            #expect(month.income == spendCalculator.summary(of: incomes.spends(inMonthOf: month.start), baseCode: "RUB", convert: Fixture.sameCurrency))
        }
    }
}
