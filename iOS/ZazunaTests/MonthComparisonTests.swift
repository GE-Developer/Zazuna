//
//  MonthComparisonTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
struct MonthComparisonTests {
    private let september = Fixture.day("2026-09-01")
    private let october = Fixture.day("2026-10-01")
    private let november = Fixture.day("2026-11-01")
    
    private var money: MoneyFormatter {
        Formatters.current.money
    }
    
    @Test func everyCategoryOfBothMonthsHasARowWithItsChange() throws {
        let usage = try twoMonths()
        let groceries = try id(of: .groceries, in: usage)
        let dining = try id(of: .dining, in: usage)
        let gifts = try id(of: .gifts, in: usage)
        let screen = usage.run { MonthComparisonViewModel(month: november) }
        let rows = screen.rows
        
        #expect(rows.map(\.id) == ["regular", groceries, gifts, dining])
        #expect(rows.map(\.isRegular) == [true, false, false, false])
        #expect(rows.map(\.amount) == [rounded(30_000), rounded(6_000), rounded(1_500), rounded(0)])
        #expect(rows.map(\.change) == [
            L10n("Compare.noChange"),
            change(1_000, 0.2),
            L10n("Compare.new"),
            change(-2_000, -1)
        ])
    }
    
    @Test func theFooterComparesTheTotalsWithTheMonthBefore() throws {
        let usage = try twoMonths()
        let screen = usage.run { MonthComparisonViewModel(month: november) }
        
        #expect(screen.totalAmount == rounded(37_500))
        #expect(screen.footer == String(format: L10n("Compare.soFar.more"), rounded(500).rounded, name(october)))
        
        screen.month = october
        
        #expect(screen.totalAmount == rounded(37_000))
        #expect(screen.footer == String(format: L10n("Compare.more"), rounded(7_000).rounded, name(september)))
        
        _ = try usage.spend(8_000, on: "2026-09-10")
        
        #expect(screen.footer == String(format: L10n("Compare.less"), rounded(1_000).rounded, name(september)))
        
        _ = try usage.spend(1_000, on: "2026-10-20")
        
        #expect(screen.footer == String(format: L10n("Compare.same"), name(september)))
    }
    
    @Test func onlyMonthsWithSomethingBeforeThemAreOffered() throws {
        let usage = try twoMonths()
        let chosen = usage.run { MonthComparisonViewModel(month: october) }
        let unknown = usage.run { MonthComparisonViewModel(month: Fixture.day("2026-03-01")) }
        
        #expect(chosen.months == [november, october])
        #expect(chosen.month == october)
        #expect(chosen.hasPrevious)
        #expect(unknown.month == november)
    }
    
    @Test func withoutAnEarlierMonthThereIsNothingToCompare() throws {
        let screen = try Usage().run { MonthComparisonViewModel(month: november) }
        
        #expect(screen.months.isEmpty)
        #expect(screen.month == november)
        #expect(!screen.hasPrevious)
        #expect(screen.footer == nil)
        #expect(screen.rows.map(\.change) == [L10n("Compare.noChange")])
        #expect(screen.emptyMessage == String(format: L10n("Compare.Empty.message"), name(october)))
    }
    
    @Test func aSpendWithoutARateIsNamedUnderTheComparison() throws {
        let usage = try twoMonths()
        let screen = usage.run { MonthComparisonViewModel(month: november) }
        let comparison = try #require(screen.footer)
        let excluded = try #require(CostSummary.excludedText(count: 1))
        
        _ = try usage.spend(5, on: "2026-11-15", code: "GEL")
        
        #expect(screen.totalAmount == rounded(37_500))
        #expect(screen.footer == comparison + "\n" + excluded)
    }
    
    private func twoMonths() throws -> Usage {
        let usage = try Usage()
        _ = try usage.payment("Аренда", 30_000, kind: .expense, first: "2026-09-01")
        try spend(5_000, on: "2026-10-05", .groceries, in: usage)
        try spend(2_000, on: "2026-10-10", .dining, in: usage)
        try spend(6_000, on: "2026-11-05", .groceries, in: usage)
        try spend(1_500, on: "2026-11-10", .gifts, in: usage)
        return usage
    }
    
    private func spend(_ amount: Decimal, on day: String, _ preset: DefaultCategory, in usage: Usage) throws {
        let category = try #require(usage.categories.category(for: preset))
        try usage.spends.save(Fixture.record(.spending, amount, on: day, categoryID: category.id))
    }
    
    private func id(of preset: DefaultCategory, in usage: Usage) throws -> String {
        try #require(usage.categories.category(for: preset)).id.uuidString
    }
    
    private func rounded(_ amount: Decimal) -> MoneyStrings {
        money.roundedStrings(amount, code: "RUB")
    }
    
    private func change(_ amount: Decimal, _ ratio: Double) -> String {
        "\(money.signedString(amount, code: "RUB")) (\(Formatters.current.percent.signedString(ratio)))"
    }
    
    private func name(_ month: Date) -> String {
        Formatters.current.dates.monthName(month, today: Usage.now)
    }
}
