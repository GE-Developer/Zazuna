//
//  CalendarMonthTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

struct CalendarMonthTests {
    private let calendar = Fixture.calendar
    
    @Test func monthStartIsMidnightOfTheFirstDay() {
        #expect(calendar.monthStart(of: Fixture.moment("2026-11-28", 15)) == Fixture.day("2026-11-01"))
        #expect(calendar.monthStart(of: Fixture.day("2026-12-01")) == Fixture.day("2026-12-01"))
    }
    
    @Test func monthNumbersRunOnAcrossTheNewYear() {
        let december = calendar.monthNumber(of: Fixture.day("2026-12-31"))
        
        #expect(december == 2026 * 12 + 11)
        #expect(calendar.monthNumber(of: Fixture.day("2027-01-01")) == december + 1)
    }
    
    @Test(arguments: ["2027-01-15", "2026-12-31", "2026-11-01"])
    func monthStringIsTheMonthOfTheDayString(day: String) {
        let date = Fixture.day(day)
        
        #expect(calendar.monthString(from: date) == String(calendar.dayString(from: date).prefix(7)))
    }
    
    @Test(arguments: [("2026-11-30", 1), ("2026-12-01", 1), ("2027-01-31", 2), ("2027-05-01", 6), ("2026-10-15", 1)])
    func aMonthThatHasBegunIsAWholeOne(day: String, months: Int) {
        #expect(calendar.monthCount(until: Fixture.day(day), today: Fixture.day("2026-11-28")) == months)
    }
}
