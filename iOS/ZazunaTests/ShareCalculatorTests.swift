//
//  ShareCalculatorTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

struct ShareCalculatorTests {
    private let calculator = ShareCalculator()
    
    @Test func fiveOrFewerSlicesAreKeptByAmount() {
        let shares = calculator.shares([Fixture.slice("b", 30), Fixture.slice("a", 50), Fixture.slice("c", 20)], otherTitle: "Other")
        
        #expect(shares.map(\.id) == ["a", "b", "c"])
        #expect(shares.map(\.percent) == [50, 30, 20])
        #expect(shares.filter(\.isOther).isEmpty)
    }
    
    @Test func exactlyTwelveSlicesHaveNoOther() {
        let slices = (1...12).map { Fixture.slice("\($0)", Decimal($0)) }
        let shares = calculator.shares(slices, otherTitle: "Other")
        
        #expect(shares.count == ShareColor.paletteSize)
        #expect(shares.filter(\.isOther).isEmpty)
    }
    
    @Test func thirteenOrMoreSlicesKeepTopElevenAndGroupTheRest() {
        let amounts = (1...13).reversed().map { $0 * 10 }
        let shares = calculator.shares(amounts.map { Fixture.slice("\($0)", Decimal($0)) }, otherTitle: "Other")
        
        #expect(shares.map(\.id) == amounts.prefix(11).map { "\($0)" } + [CostShare.otherID])
        #expect(shares.last?.amount == 30)
        #expect(shares.last?.title == "Other")
    }
    
    @Test func uncategorizedSliceAlwaysGoesLast() {
        let slices = [Fixture.slice(CostShare.otherID, 90), Fixture.slice("a", 5), Fixture.slice("b", 5)]
        let shares = calculator.shares(slices, otherTitle: "Other")
        
        #expect(shares.map(\.id) == ["a", "b", CostShare.otherID])
        #expect(shares.last?.amount == 90)
    }
    
    @Test func zeroAndNegativeSlicesAreIgnored() {
        let shares = calculator.shares([Fixture.slice("a", 0), Fixture.slice("b", -5), Fixture.slice("c", 10)], otherTitle: "Other")
        
        #expect(shares.map(\.id) == ["c"])
        #expect(shares.first?.percent == 100)
    }
    
    @Test func equalAmountsAreOrderedByTitle() {
        let shares = calculator.shares([Fixture.slice("2", 10, title: "Кафе"), Fixture.slice("1", 10, title: "Аптека")], otherTitle: "Other")
        
        #expect(shares.map(\.title) == ["Аптека", "Кафе"])
    }
    
    @Test(arguments: [
        [Decimal(1), 1, 1],
        [1, 1, 1, 1, 1, 1, 1],
        [333, 333, 334],
        [0.5, 99.5],
        [7, 13, 29, 51],
        [1, 2, 3, 4, 5, 6, 7, 8, 9]
    ])
    func percentsAlwaysAddUpToOneHundred(amounts: [Decimal]) {
        let shares = calculator.shares(amounts.enumerated().map { Fixture.slice("\($0.offset)", $0.element) }, otherTitle: "Other")
        
        #expect(shares.map(\.percent).reduce(0, +) == 100)
    }
    
    @Test func largestRemainderGivesTheSpareUnitToTheFirstTie() {
        let shares = calculator.shares([Fixture.slice("a", 1), Fixture.slice("b", 1), Fixture.slice("c", 1)], otherTitle: "Other")
        
        #expect(shares.map(\.percent) == [34, 33, 33])
    }
    
    @Test func noPositiveSlicesGiveNoShares() {
        #expect(calculator.shares([Fixture.slice("a", 0)], otherTitle: "Other").isEmpty)
    }
    
    @Test func sharesAddUpToTheTotalAndPercentsToAHundred() {
        let slices = (1...15).map { Fixture.slice("c\($0)", Decimal($0 * 7)) } + [Fixture.slice(CostShare.otherID, 3)]
        let shares = calculator.shares(slices, otherTitle: "Other")
        let total = slices.reduce(Decimal(0)) { $0 + $1.amount }
        
        #expect(shares.count == ShareColor.paletteSize)
        #expect(shares.reduce(Decimal(0)) { $0 + $1.amount } == total)
        #expect(shares.reduce(0) { $0 + $1.percent } == 100)
    }
}

struct PercentFormatterTests {
    private let formatter = PercentFormatter(locale: Locale(identifier: "en_US"))
    
    private func share(percent: Int, fraction: Double) -> CostShare {
        CostShare(id: "a", title: "A", color: .category(index: 0), amount: 1, fraction: fraction, percent: percent)
    }
    
    @Test func tinyShareIsShownAsLessThanOnePercent() {
        #expect(formatter.string(for: share(percent: 0, fraction: 0.004)) == "<1%")
    }
    
    @Test func almostWholeShareIsShownAsMoreThanNinetyNinePercent() {
        #expect(formatter.string(for: share(percent: 100, fraction: 0.996)) == ">99%")
    }
    
    @Test func regularShareIsShownAsIs() {
        #expect(formatter.string(for: share(percent: 37, fraction: 0.37)) == "37%")
        #expect(formatter.string(for: share(percent: 100, fraction: 1)) == "100%")
    }
    
    @Test func ratioUsesTrueMinusAndOneDecimal() {
        let percent = PercentFormatter(locale: Locale(identifier: "ru_RU"))
        
        #expect(percent.ratioString(0.033).hasPrefix("3,3"))
        #expect(percent.ratioString(-0.004).hasPrefix("\u{2212}0,4"))
    }
}
