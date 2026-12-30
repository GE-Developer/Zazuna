//
//  CardPeriodFormatterTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
struct CardPeriodFormatterTests {
    private let locale = Locale(identifier: "en_US")
    private let calendar = Fixture.calendar
    
    // MARK: - Titles
    
    @Test func aMonthIsWholeUpToItsLastDayOrTheDayOfTheCard() {
        #expect(title("2026-11-01", "2026-11-30", on: "2026-12-10") == month("2026-11-01"))
        #expect(title("2026-11-01", "2026-11-28", on: "2026-11-28") == month("2026-11-01"))
        #expect(title("2026-11-01", "2026-11-28", on: "2026-11-29") == text("2026-11-01", "2026-11-28"))
        #expect(title("2026-11-02", "2026-11-28", on: "2026-11-28") == text("2026-11-02", "2026-11-28"))
        #expect(title("2026-10-01", "2026-11-28", on: "2026-11-28") == text("2026-10-01", "2026-11-28"))
        #expect(title("2028-02-01", "2028-02-28", on: "2028-03-05") == text("2028-02-01", "2028-02-28"))
        #expect(title("2028-02-01", "2028-02-29", on: "2028-03-05") == month("2028-02-01"))
        #expect(title("2025-12-01", "2025-12-31", on: "2026-01-02") == month("2025-12-01"))
    }
    
    @Test func theFirstDayAloneIsNeitherAMonthNorAYear() {
        #expect(title("2026-11-01", "2026-11-01", on: "2026-11-01") == text("2026-11-01", "2026-11-01"))
        #expect(title("2026-01-01", "2026-01-01", on: "2026-01-01") == text("2026-01-01", "2026-01-01"))
    }
    
    @Test func aYearIsNamedOnceItOutgrowsJanuary() {
        #expect(title("2026-01-01", "2026-01-15", on: "2026-01-15") == month("2026-01-01"))
        #expect(title("2026-01-01", "2026-02-01", on: "2026-02-01") == "2026")
        #expect(title("2025-01-01", "2025-12-31", on: "2026-11-28") == "2025")
        #expect(title("2025-01-01", "2025-12-30", on: "2026-11-28") == text("2025-01-01", "2025-12-30"))
        #expect(title("2025-01-01", "2026-01-15", on: "2026-01-15") == text("2025-01-01", "2026-01-15"))
    }
    
    @Test func threeMonthsAndAllTimeAreReadOnTheDayOfTheCard() {
        let periods = formatter(at: "2026-12-10")
        
        #expect(title("2026-09-01", "2026-11-28", on: "2026-11-28", at: "2026-12-10") == periods.title(of: .lastThreeMonths))
        #expect(title("2026-09-01", "2026-11-28", on: "2026-12-10", at: "2026-12-10") == text("2026-09-01", "2026-11-28"))
        #expect(title("2006-11-28", "2026-11-28", on: "2026-11-28", at: "2026-12-10") == periods.title(of: .allTime))
        #expect(title("2006-11-28", "2026-11-28", on: "2026-12-10", at: "2026-12-10") == text("2006-11-28", "2026-11-28"))
    }
    
    // MARK: - Refreshing
    
    @Test func aWholePeriodRefreshesToItsOwnEndAndAnOpenOneToToday() {
        #expect(refreshed("2026-11-01", "2026-11-28", on: "2026-11-28", at: "2026-11-29") == "2026-11-29")
        #expect(refreshed("2026-11-01", "2026-11-28", on: "2026-11-28", at: "2026-12-10") == "2026-11-30")
        #expect(refreshed("2026-11-20", "2026-11-28", on: "2026-11-28", at: "2026-12-10") == "2026-12-10")
        #expect(refreshed("2026-01-01", "2026-11-28", on: "2026-11-28", at: "2026-12-10") == "2026-12-10")
        #expect(refreshed("2026-01-01", "2026-11-28", on: "2026-11-28", at: "2027-02-03") == "2026-12-31")
    }
    
    @Test func aPeriodThatDidNotEndOnTheDayOfTheCardStays() {
        #expect(refreshed("2026-11-01", "2026-11-20", on: "2026-11-28", at: "2026-12-10") == "2026-11-20")
        #expect(refreshed("2026-11-01", "2026-11-30", on: "2026-11-28", at: "2026-12-10") == "2026-11-30")
    }
    
    // MARK: - Dates of a query
    
    @Test func aPresetBecomesTheDatesOfTheCard() {
        let periods = formatter(at: "2026-12-10")
        let lastMonth = periods.dated(SearchQuery(preset: .lastMonth), on: Fixture.day("2026-01-15"))
        let allTime = periods.dated(SearchQuery(preset: .allTime), on: Fixture.day("2026-11-28"))
        
        #expect([lastMonth.from, lastMonth.to] == ["2025-12-01", "2025-12-31"])
        #expect(lastMonth.preset == nil)
        #expect([allTime.from, allTime.to] == ["2006-12-10", "2026-11-28"])
    }
    
    @Test func choosingAnotherPeriodDropsTheComparisonAndKeepsTheRest() {
        let query = SearchQuery(intent: .compare, words: ["кофе"], from: "2026-09-01", to: "2026-09-30", compareFrom: "2026-08-01", compareTo: "2026-08-31")
        let periods = formatter(at: "2026-11-28")
        let same = periods.dated(query, on: Fixture.day("2026-11-28"))
        let chosen = periods.dated(query, as: .thisMonth)
        
        #expect(same == query)
        #expect([chosen.from, chosen.to, chosen.compareFrom, chosen.compareTo] == ["2026-11-01", "2026-11-28", "", ""])
        #expect(chosen.words == ["кофе"])
    }
    
    // MARK: - Helpers
    
    private func formatter(at now: String) -> CardPeriodFormatter {
        CardPeriodFormatter(locale: locale, calendar: calendar, now: Fixture.moment(now, 15))
    }
    
    private func title(_ from: String, _ to: String, on day: String, at now: String = "2026-11-28") -> String {
        formatter(at: now).title(from: Fixture.day(from), to: Fixture.day(to), day: Fixture.moment(day, 9))
    }
    
    private func text(_ from: String, _ to: String) -> String {
        formatter(at: "2026-11-28").text(from: Fixture.day(from), to: Fixture.day(to))
    }
    
    private func month(_ day: String) -> String {
        SpendDateFormatter(calendar: calendar, locale: locale).monthTitle(Fixture.day(day), today: Usage.now)
    }
    
    private func refreshed(_ from: String, _ to: String, on day: String, at now: String) -> String {
        calendar.dayString(from: formatter(at: now).refreshedEnd(from: Fixture.day(from), to: Fixture.day(to), day: Fixture.day(day)))
    }
}
