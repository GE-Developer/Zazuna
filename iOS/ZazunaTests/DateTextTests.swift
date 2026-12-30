//
//  DateTextTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
struct DateTextTests {
    private let today = Fixture.day("2026-11-27")
    
    @Test(arguments: [
        ("2026-11-27", RelativeDay.ahead(.today)),
        ("2026-11-28", .ahead(.tomorrow)),
        ("2026-11-30", .ahead(.days(3))),
        ("2026-11-26", .yesterday),
        ("2026-11-25", .daysAgo(2)),
        ("2026-11-01", .daysAgo(26))
    ])
    func dayIsNamedRelativeToToday(day: String, expected: RelativeDay) {
        #expect(RelativeDay(from: today.addingTimeInterval(36_000), to: Fixture.day(day), calendar: Fixture.calendar) == expected)
    }
    
    @Test func dayKeepsTheMonthWithItsNumber() {
        let russian = IncomeDateFormatter(calendar: Fixture.calendar, locale: Locale(identifier: "ru_RU"))
        let english = IncomeDateFormatter(calendar: Fixture.calendar, locale: Locale(identifier: "en_US"))
        let texts = [russian, english].map { $0.dayText(Fixture.day("2026-11-28")) }
        
        #expect(texts.map { Fixture.plain($0) } == ["28 ноября", "November 28"])
        #expect(texts.allSatisfy { !$0.contains(" ") })
    }
    
    @Test func capsuleNamesOnlyTheMonthAndAddsAPlainYearForOtherYears() {
        let russian = SpendDateFormatter(calendar: Fixture.calendar, locale: Locale(identifier: "ru_RU"))
        let english = SpendDateFormatter(calendar: Fixture.calendar, locale: Locale(identifier: "en_US"))
        let november = Fixture.day("2026-11-01")
        let name = russian.monthName(november, today: today)
        
        #expect(name.first?.isLowercase == true)
        #expect(russian.monthTitle(november, today: today) == name.capitalizedFirst(with: russian.locale))
        #expect(russian.monthTitle(Fixture.day("2025-11-01"), today: today) == name.capitalizedFirst(with: russian.locale) + " 2025")
        #expect(english.monthTitle(Fixture.day("2025-11-01"), today: today) == english.monthName(november, today: today) + " 2025")
    }
}
