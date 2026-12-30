//
//  CoderTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

struct CoderTests {
    @Test func pausesRoundTrip() {
        let coder = PauseCoder()
        let pauses = [
            PausePeriod(start: Fixture.day("2026-03-01"), end: Fixture.day("2026-03-10")),
            PausePeriod(start: Fixture.day("2026-04-01"))
        ]
        let text = coder.text(from: pauses)
        
        #expect(text == "2026-03-01/2026-03-10;2026-04-01/")
        #expect(coder.pauses(from: text) == pauses)
        #expect(coder.pauses(from: "garbage;2026-13-45").isEmpty)
    }
    
    @Test func pastPricesRoundTrip() {
        let coder = PastPriceCoder()
        let prices = [
            PastPrice(amount: Decimal(string: "12.5"), end: Fixture.day("2026-03-01")),
            PastPrice(amount: nil, end: Fixture.day("2026-04-01"))
        ]
        let text = coder.text(from: prices)
        
        #expect(text == "12.5/2026-03-01;/2026-04-01")
        #expect(coder.prices(from: text) == prices)
        #expect(coder.prices(from: "abc/2026-03-01").isEmpty)
    }
    
    @Test func goalSplitsKeepTheirStoredTextSortedByGoal() {
        let coder = GoalSplitCoder()
        let first = "0F5E1C1A-0000-4000-8000-000000000001"
        let second = "B7D2A3C4-0000-4000-8000-000000000002"
        let amounts: [String: Decimal] = [second: Decimal(string: "12.5")!, first: 10]
        let text = coder.text(from: amounts)
        
        #expect(text == "\(first)=10;\(second)=12.5")
        #expect(coder.amounts(from: text) == amounts)
        #expect(coder.amounts(from: "\(first)=1;\(first)=2") == [first: 2])
    }
    
    @Test func emptyTextsGiveNothingAndNothingGivesEmptyTexts() {
        #expect(PauseCoder().pauses(from: "").isEmpty)
        #expect(PastPriceCoder().prices(from: "").isEmpty)
        #expect(GoalSplitCoder().amounts(from: "").isEmpty)
        #expect(PauseCoder().text(from: []) == "")
        #expect(PastPriceCoder().text(from: []) == "")
        #expect(GoalSplitCoder().text(from: [:]) == "")
    }
    
    @Test func brokenPartsAreSkippedAndTheRestIsKept() {
        let pauses = PauseCoder().pauses(from: ";2026-03-01/;/2026-04-01;2026-05-01;2026-06-01/2026-06-10/x;2026-07-01/2026-07-05")
        #expect(pauses == [
            PausePeriod(start: Fixture.day("2026-03-01")),
            PausePeriod(start: Fixture.day("2026-07-01"), end: Fixture.day("2026-07-05"))
        ])
        
        let prices = PastPriceCoder().prices(from: "10/2026-01-01;;x/2026-02-01;5/;7/2026-03-01/9;/2026-04-01")
        #expect(prices == [
            PastPrice(amount: 10, end: Fixture.day("2026-01-01")),
            PastPrice(amount: nil, end: Fixture.day("2026-04-01"))
        ])
        
        let splits = GoalSplitCoder().amounts(from: "trip=100;broken;=5;car=;flat=1=2;home=0")
        let hundred: Decimal = 100
        let zero: Decimal = 0
        #expect(splits == ["trip": hundred, "home": zero])
    }
    
    @Test func amountsDoNotDependOnTheDeviceLanguage() {
        let amounts: [String: Decimal] = ["car": Decimal(string: "1234567.89")!, "trip": Decimal(string: "0.07")!]
        let text = GoalSplitCoder().text(from: amounts)
        
        #expect(text == "car=1234567.89;trip=0.07")
        #expect(GoalSplitCoder().amounts(from: text) == amounts)
        #expect(PastPriceCoder().text(from: [PastPrice(amount: Decimal(string: "1234.5"), end: Fixture.day("2026-01-01"))]) == "1234.5/2026-01-01")
    }
}
