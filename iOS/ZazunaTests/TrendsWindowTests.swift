//
//  TrendsWindowTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

struct TrendsWindowTests {
    private let calculator = CashflowCalculator(calendar: Fixture.calendar)
    private let current = CashflowCalculator(calendar: Fixture.calendar).number(of: Fixture.day("2026-11-27"))
    private let custom = MonthSpan(first: 0, last: 0)
    
    private func months(_ span: MonthSpan) -> [Date] {
        span.numbers.map(calculator.start(ofMonth:))
    }
    
    @Test func presetsEndWithTheCurrentMonth() {
        #expect(months(calculator.span(of: .quarter, custom: custom, page: 0, current: current)) == Fixture.days("2026-09-01", "2026-10-01", "2026-11-01"))
        #expect(calculator.span(of: .halfYear, custom: custom, page: 0, current: current).count == 6)
        #expect(months(calculator.span(of: .year, custom: custom, page: 0, current: current)).first == Fixture.day("2025-12-01"))
    }
    
    @Test func pagingMovesTheWholeWindowBack() {
        let first = calculator.span(of: .quarter, custom: custom, page: 1, current: current)
        let second = calculator.span(of: .quarter, custom: custom, page: 2, current: current)
        
        #expect(months(first) == Fixture.days("2026-06-01", "2026-07-01", "2026-08-01"))
        #expect(second.last == first.first - 1)
    }
    
    @Test func customWindowKeepsItsLengthWhilePaging() {
        let chosen = MonthSpan(first: current - 13, last: current - 10)
        
        #expect(calculator.span(of: .custom, custom: chosen, page: 0, current: current) == chosen)
        #expect(calculator.span(of: .custom, custom: chosen, page: 1, current: current) == chosen.shifted(by: -4))
    }
    
    @Test func freeVersionOpensTheCurrentMonthAndFiveBefore() {
        let year = calculator.span(of: .year, custom: custom, page: 0, current: current)
        let half = calculator.span(of: .halfYear, custom: custom, page: 0, current: current)
        let locked = calculator.lockedSpan(of: year, current: current, isPremium: false)
        
        #expect(calculator.freeSpan(current: current).count == PremiumRules.freeTrendMonths)
        #expect(locked.map(months) == Fixture.days("2025-12-01", "2026-01-01", "2026-02-01", "2026-03-01", "2026-04-01", "2026-05-01"))
        #expect(calculator.lockedSpan(of: half, current: current, isPremium: false) == nil)
        #expect(calculator.lockedSpan(of: year, current: current, isPremium: true) == nil)
        #expect(calculator.lockedSpan(of: half.shifted(by: -6), current: current, isPremium: false) == half.shifted(by: -6))
    }
    
    @Test func monthsOutsideTheHistoryAreEmpty() {
        var october = FlowMonth(start: Fixture.day("2026-10-01"))
        october.outgoing = CostSummary(amount: 300)
        let shown = calculator.months(in: MonthSpan(first: current - 2, last: current), of: [october])
        
        #expect(shown.map(\.start) == Fixture.days("2026-09-01", "2026-10-01", "2026-11-01"))
        #expect(shown.map(\.outgoing.amount) == [0, 300, 0])
    }
    
    @Test func presetsCoverThisYearAndTheLastOne() {
        #expect(months(TrendsPreset.yearToDate.span(current: current)).first == Fixture.day("2026-01-01"))
        #expect(TrendsPreset.yearToDate.span(current: current).last == current)
        #expect(months(TrendsPreset.lastYear.span(current: current)) == (1...12).map { Fixture.day(String(format: "2025-%02d-01", $0)) })
    }
    
    @Test(arguments: ["Pacific/Kiritimati", "Pacific/Pago_Pago", "Asia/Kathmandu", "Europe/Moscow", "America/Santiago", "Australia/Lord_Howe"])
    func monthNumbersRoundTripInEveryTimeZone(zone: String) throws {
        var calendar = Calendar.zazuna
        calendar.timeZone = try #require(TimeZone(identifier: zone))
        let calculator = CashflowCalculator(calendar: calendar)
        
        for number in (2025 * 12)...(2027 * 12 + 2) {
            let start = calculator.start(ofMonth: number)
            let next = calculator.start(ofMonth: number + 1)
            
            #expect(calculator.number(of: start) == number, "\(zone) \(number)")
            #expect(calculator.number(of: next.addingTimeInterval(-1)) == number, "\(zone) last second of \(number)")
            #expect(calendar.component(.day, from: start) == 1)
        }
    }
    
    @Test(arguments: [CashflowRange.quarter, .halfYear, .year])
    func everyPresetEndsWithTheCurrentMonthAndPagesByItsLength(range: CashflowRange) throws {
        let length = try #require(range.months)
        
        for page in 0..<5 {
            let span = calculator.span(of: range, custom: custom, page: page, current: current)
            
            #expect(span.count == length)
            #expect(span.last == current - page * length)
            #expect(span.numbers.count == length)
        }
    }
    
    @Test func oneMonthCustomWindowPagesMonthByMonth() {
        let one = MonthSpan(first: current, last: current)
        
        #expect(calculator.span(of: .custom, custom: one, page: 1, current: current) == MonthSpan(first: current - 1, last: current - 1))
        #expect(calculator.span(of: .custom, custom: one, page: 7, current: current) == MonthSpan(first: current - 7, last: current - 7))
    }
    
    @Test func sixthMonthBackIsTheFirstLockedOne() {
        let seven = MonthSpan(first: current - 6, last: current)
        let six = MonthSpan(first: current - 5, last: current)
        let longest = MonthSpan(first: current - 23, last: current)
        let past = MonthSpan(first: current - 30, last: current - 20)
        
        #expect(calculator.lockedSpan(of: seven, current: current, isPremium: false) == MonthSpan(first: current - 6, last: current - 6))
        #expect(calculator.lockedSpan(of: six, current: current, isPremium: false) == nil)
        #expect(calculator.lockedSpan(of: longest, current: current, isPremium: false)?.count == 18)
        #expect(calculator.lockedSpan(of: past, current: current, isPremium: false) == past)
        #expect(calculator.lockedSpan(of: longest, current: current, isPremium: true) == nil)
    }
    
    @Test func presetsInJanuaryAreOneMonthAndTheWholeLastYear() {
        let january = calculator.number(of: Fixture.day("2027-01-03"))
        
        #expect(TrendsPreset.yearToDate.span(current: january) == MonthSpan(first: january, last: january))
        #expect(TrendsPreset.lastYear.span(current: january) == MonthSpan(first: january - 12, last: january - 1))
        #expect(calculator.start(ofMonth: TrendsPreset.lastYear.span(current: january).first) == Fixture.day("2026-01-01"))
        #expect(TrendsPreset.lastYear.span(current: january).count == 12)
    }
    
    @Test func customWindowPagesForwardButNeverPastTheCurrentMonth() {
        let lastYear = TrendsPreset.lastYear.span(current: current)
        let early = MonthSpan(first: current - 30, last: current - 28)
        
        #expect(calculator.span(of: .custom, custom: lastYear, page: -1, current: current) == MonthSpan(first: current - 11, last: current))
        #expect(calculator.span(of: .custom, custom: early, page: -2, current: current) == early.shifted(by: 6))
        #expect(calculator.span(of: .custom, custom: early, page: -20, current: current) == MonthSpan(first: current - 2, last: current))
        #expect(calculator.span(of: .year, custom: custom, page: 0, current: current).last == current)
    }
    
    @Test func earlierWindowIsPaywalledOnlyWhenAllOfItIsLocked() {
        let partly = MonthSpan(first: current - 7, last: current - 4)
        let wholly = MonthSpan(first: current - 9, last: current - 6)
        
        #expect(!calculator.isLocked(partly, current: current, isPremium: false))
        #expect(calculator.isLocked(wholly, current: current, isPremium: false))
        #expect(!calculator.isLocked(wholly, current: current, isPremium: true))
        #expect(!calculator.isLocked(MonthSpan(first: current - 5, last: current), current: current, isPremium: false))
    }
    
    @Test(arguments: zip(["Europe/Moscow", "America/New_York", "Asia/Tokyo"], ["America/New_York", "Europe/Moscow", "Pacific/Honolulu"]))
    func historyFromAnotherTimeZoneKeepsEveryMonth(home: String, away: String) throws {
        var built = Calendar.zazuna
        built.timeZone = try #require(TimeZone(identifier: home))
        var shown = Calendar.zazuna
        shown.timeZone = try #require(TimeZone(identifier: away))
        let spends = [
            Spend(amount: 300, currencyCode: "RUB", day: try #require(built.date(fromDay: "2026-10-15"))),
            Spend(amount: 200, currencyCode: "RUB", day: try #require(built.date(fromDay: "2026-11-01")))
        ]
        let history = CashflowCalculator(calendar: built).months(
            payments: [],
            spends: spends,
            incomes: [],
            categories: [],
            today: try #require(built.date(fromDay: "2026-11-27")),
            baseCode: "RUB",
            convert: Fixture.sameCurrency
        )
        let calculator = CashflowCalculator(calendar: shown)
        let current = calculator.number(of: try #require(shown.date(fromDay: "2026-11-27")))
        let window = calculator.months(in: MonthSpan(first: current - 2, last: current), of: history)
        let amounts: [Decimal] = [0, 300, 200]
        
        #expect(window.map(\.outgoing.amount) == amounts)
        #expect(window.map { shown.dayString(from: $0.start) } == ["2026-09-01", "2026-10-01", "2026-11-01"])
    }
}
