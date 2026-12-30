//
//  UsualSpendingTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

struct UsualSpendingTests {
    @Test func aFirstMonthHasNothingToCompareWith() {
        #expect(usual(before: "2026-11", in: []) == nil)
        #expect(usual(before: "2026-11", in: [("2026-11", 500), ("2026-12", 700)]) == nil)
        #expect(usual(before: "2026-11", in: [("2026-07", 500)]) == nil)
    }
    
    @Test func oneEarlierMonthIsNamed() {
        let usual = usual(before: "2026-11", in: [("2026-07", 900), ("2026-10", 500), ("2026-11", 100)])
        
        #expect(usual?.onlyMonth == month("2026-10"))
        #expect(usual?.amount == 500)
    }
    
    @Test func severalMonthsAreAveragedAcrossAYear() {
        let usual = usual(before: "2026-02", in: [("2025-11", 100), ("2025-12", 200), ("2026-01", 600), ("2026-02", 5_000)])
        
        #expect(usual?.onlyMonth == nil)
        #expect(usual?.months == ["2025-11", "2025-12", "2026-01"].map { month($0) })
        #expect(usual?.amount == 300)
    }
    
    @Test func aMonthWithIncomeOnlyDoesNotCount() {
        let usual = usual(before: "2026-11", in: [("2026-09", 0), ("2026-10", 500)])
        
        #expect(usual?.onlyMonth == month("2026-10"))
        #expect(usual?.amount == 500)
    }
    
    @Test func onlyMonthsWithSpendingBeforeTheMonthAreUsual() {
        let history: [(start: Date, outgoing: Decimal)] = [
            (month("2026-07"), 900), (month("2026-08"), 100), (month("2026-09"), 0), (month("2026-10"), 300), (month("2026-11"), 5)
        ]
        
        #expect(UsualSpending.months(of: month("2026-11"), in: history, calendar: Fixture.calendar) == [month("2026-08"), month("2026-10")])
    }
    
    @Test func theSameDaysOfEarlierMonthsRunFromTheOldest() {
        #expect(spans(from: "2026-12-01", to: "2026-12-05") == ["2026-09-01..2026-09-05", "2026-10-01..2026-10-05", "2026-11-01..2026-11-05"])
        #expect(spans(from: "2026-05-01", to: "2026-05-30") == ["2026-02-01..2026-02-28", "2026-03-01..2026-03-30", "2026-04-01..2026-04-30"])
    }
    
    @Test func aWholeMonthIsComparedWithWholeMonths() {
        #expect(spans(from: "2026-11-01", to: "2026-11-30") == ["2026-08-01..2026-08-31", "2026-09-01..2026-09-30", "2026-10-01..2026-10-31"])
    }
    
    // MARK: - Helpers
    
    private func spans(from: String, to: String) -> [String] {
        UsualSpending.spans(from: Fixture.day(from), to: Fixture.day(to), calendar: Fixture.calendar).map { span in
            [span.from, span.to].map { Fixture.calendar.dayString(from: $0) }.joined(separator: "..")
        }
    }
    
    private func month(_ month: String) -> Date {
        Fixture.day(month + "-01")
    }
    
    private func usual(before start: String, in history: [(month: String, outgoing: Decimal)]) -> UsualSpending? {
        UsualSpending(before: month(start), history: history.map { (start: month($0.month), outgoing: $0.outgoing) }, calendar: Fixture.calendar)
    }
}
