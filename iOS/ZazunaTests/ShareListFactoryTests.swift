//
//  ShareListFactoryTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
struct ShareListFactoryTests {
    @Test func fourLinesAreShownWithoutARest() throws {
        let item = try #require(list(of: [40, 30, 20, 10].enumerated().map { line($0.offset, $0.element) }))
        
        #expect(item.rows.map(\.id) == ["0", "1", "2", "3"])
        #expect(item.shownCount == 4)
        #expect(item.shares == item.allShares)
        #expect(item.rest == nil)
    }
    
    @Test func fiveLinesBecomeThreeAndARestThatAddsUp() throws {
        let amounts: [Decimal] = [5, 40, 10, 25, 20]
        let item = try #require(list(of: amounts.enumerated().map { line($0.offset, $0.element) }))
        let rest = try #require(item.rest)
        
        #expect(item.rows.map(\.id) == ["1", "3", "4", "2", "0"])
        #expect(item.shownCount == 3)
        #expect(item.shares.map(\.amount) == [40, 25, 20, 15])
        #expect(item.shares.reduce(0) { $0 + $1.percent } == 100)
        #expect(item.allShares.reduce(0) { $0 + $1.percent } == 100)
        #expect(rest.title == L10n("\(2) Assistant.moreCategories"))
        #expect(rest.amount == money(15))
        #expect(rest.label.contains(rest.percent))
    }
    
    @Test func unevenPercentsStillAddUpToAHundred() throws {
        let item = try #require(list(of: (0..<7).map { line($0, 1) }))
        
        #expect(item.shares.reduce(0) { $0 + $1.percent } == 100)
        #expect(item.allShares.reduce(0) { $0 + $1.percent } == 100)
    }
    
    @Test func coloursStayTheSameAfterExpanding() throws {
        let item = try #require(list(of: (0..<6).map { line($0, Decimal(60 - $0 * 10), colorIndex: 2) }))
        
        #expect(item.shares.dropLast().map(\.color) == Array(item.allShares.prefix(3)).map(\.color))
        #expect(item.rows.map(\.color) == item.allShares.map(\.color))
        #expect(item.shares.last?.color == .category(index: nil))
    }
    
    @Test func onlyEqualTitlesNameTheirKind() throws {
        let item = try #require(list(of: [
            line(0, 50, title: "Дом", kind: .spending),
            line(1, 30, title: "Дом", kind: .expense),
            line(2, 20, title: "Кафе", kind: .spending)
        ]))
        
        #expect(item.rows.map { $0.detail.components(separatedBy: "\n").count } == [2, 2, 1])
        #expect(item.rows.prefix(2).map { $0.detail.components(separatedBy: "\n")[0] } == [CategoryKind.spending, .expense].map(\.pluralTitle))
    }
    
    @Test func linesWithoutMoneyAreLeftOut() throws {
        let item = try #require(list(of: [line(0, 10), line(1, 0)]))
        
        #expect(item.rows.map(\.id) == ["0"])
        #expect(list(of: [line(0, 0)]) == nil)
        #expect(list(of: []) == nil)
    }
    
    // MARK: - Helpers
    
    private func line(_ index: Int, _ amount: Decimal, title: String? = nil, kind: CategoryKind = .spending, colorIndex: Int? = nil) -> ShareLine {
        ShareLine(
            id: "\(index)",
            title: title ?? "\(index)",
            kind: kind,
            category: PaymentCategory(kind: kind, sortOrder: index, colorSlot: colorIndex ?? index),
            amount: amount,
            route: nil
        )
    }
    
    private func money(_ amount: Decimal) -> MoneyStrings {
        MoneyFormatter(locale: LanguageManager.shared.locale).trimmedStrings(amount, code: Usage.baseCode)
    }
    
    private func list(of lines: [ShareLine]) -> ShareListItem? {
        ShareListFactory(locale: LanguageManager.shared.locale) { money($0) }.item(for: lines)
    }
}
