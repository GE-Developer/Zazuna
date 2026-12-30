//
//  CalendarTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

struct CalendarTests {
    @Test func dayStringRoundTrips() {
        let date = Fixture.day("2026-03-05")
        
        #expect(Fixture.calendar.dayString(from: date) == "2026-03-05")
        #expect(Fixture.calendar.date(fromDay: "2026-03-05") == date)
    }
    
    @Test(arguments: ["", "2026-03", "2026/03/05", "abc"])
    func invalidDayGivesNoDate(text: String) {
        #expect(Fixture.calendar.date(fromDay: text) == nil)
    }
}

struct DuePeriodTests {
    private let today = Fixture.day("2026-03-10")
    
    @Test(arguments: [
        ("2026-03-08", DuePeriod.today),
        ("2026-03-10", .today),
        ("2026-03-11", .tomorrow),
        ("2026-03-13", .days(3)),
        ("2026-03-17", .weeks(1)),
        ("2026-03-24", .weeks(2)),
        ("2026-04-10", .nextMonth),
        ("2026-04-12", .days(33)),
        ("2026-05-10", .months(2))
    ])
    func period(due: String, expected: DuePeriod) {
        #expect(DuePeriod(from: today, to: Fixture.day(due), calendar: Fixture.calendar) == expected)
    }
}

struct PausePeriodTests {
    @Test func startIsIncludedAndEndIsNot() {
        let pause = PausePeriod(start: Fixture.day("2026-03-01"), end: Fixture.day("2026-03-10"))
        
        #expect(pause.contains(Fixture.day("2026-03-01")))
        #expect(pause.contains(Fixture.day("2026-03-09")))
        #expect(!pause.contains(Fixture.day("2026-03-10")))
        #expect(!pause.contains(Fixture.day("2026-02-28")))
    }
    
    @Test func openPauseLastsForever() {
        #expect(PausePeriod(start: Fixture.day("2026-03-01")).contains(Fixture.day("2030-01-01")))
    }
    
    @Test func togglingPauseOpensAndClosesAPeriod() {
        var payment = Fixture.payment()
        payment.togglePause(today: Fixture.day("2026-03-01"))
        
        #expect(payment.isArchived)
        #expect(payment.pauses == [PausePeriod(start: Fixture.day("2026-03-01"))])
        
        payment.togglePause(today: Fixture.day("2026-03-20"))
        
        #expect(!payment.isArchived)
        #expect(payment.pauses == [PausePeriod(start: Fixture.day("2026-03-01"), end: Fixture.day("2026-03-20"))])
    }
}
