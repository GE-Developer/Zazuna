//
//  ComparableMonthsTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
struct ComparableMonthsTests {
    private func comparableMonths() throws -> ComparableMonths {
        let usage = try Usage()
        _ = try usage.payment("Аренда", 30_000, kind: .expense, first: "2026-05-03", last: "2026-06-03")
        _ = try usage.spend(700, on: "2026-07-10")
        _ = try usage.spend(400, on: "2026-09-15")
        return usage.run { ComparableMonths() }
    }
    
    @Test func monthsAfterSpendsOrBillsAreComparedAndAGapIsNot() throws {
        let months = try comparableMonths().months(today: Usage.today)
        
        #expect(months == Fixture.days("2026-10-01", "2026-08-01", "2026-07-01"))
    }
    
    @Test func hasDataLooksAtThePreviousMonth() throws {
        let comparable = try comparableMonths()
        let today = Usage.today
        
        #expect(comparable.hasData(before: Fixture.day("2026-06-01"), today: today))
        #expect(comparable.hasData(before: Fixture.day("2026-07-01"), today: today))
        #expect(comparable.hasData(before: Fixture.day("2026-08-01"), today: today))
        #expect(!comparable.hasData(before: Fixture.day("2026-09-01"), today: today))
        #expect(comparable.hasData(before: Fixture.day("2026-10-01"), today: today))
        #expect(!comparable.hasData(before: Fixture.day("2026-11-01"), today: today))
    }
}
