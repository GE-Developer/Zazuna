//
//  GreetingTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
struct GreetingTests {
    @Test(arguments: [
        (0, DayPeriod.night), (4, .night), (5, .morning), (11, .morning), (12, .afternoon),
        (17, .afternoon), (18, .evening), (22, .evening), (23, .night)
    ])
    func hourFallsIntoItsPartOfTheDay(_ pair: (Int, DayPeriod)) {
        #expect(DayPeriod(hour: pair.0) == pair.1)
    }
    
    @Test func dateUsesTheCalendarHour() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Tbilisi") ?? .gmt
        let date = calendar.date(from: DateComponents(year: 2026, month: 12, day: 7, hour: 19)) ?? .now
        
        #expect(DayPeriod(date: date, calendar: calendar) == .evening)
    }
    
    @Test func namedGreetingKeepsTheNameIsolated() {
        let text = DayPeriod.evening.greeting(name: "Михаил")
        
        #expect(text.contains("\u{2068}Михаил\u{2069}"))
        #expect(DayPeriod.evening.greeting != text)
    }
    
    @Test func namesAreTrimmedCollapsedAndLimited() {
        #expect(AuthValidator.normalizedName("  Mike   Smith  ") == "Mike Smith")
        #expect(AuthValidator.normalizedName(String(repeating: "a", count: 40)).count == AuthValidator.maxNameLength)
        #expect(AuthValidator.normalizedName(String(repeating: "e\u{0301}", count: 30)).unicodeScalars.count <= AuthValidator.maxNameScalars)
        #expect(AuthValidator.normalizedName("   ").isEmpty)
    }
    
    @Test func typedNamesAreCappedButKeepTheirSpaces() {
        #expect(AuthValidator.clampedName("Mike ") == "Mike ")
        #expect(AuthValidator.clampedName(String(repeating: "a", count: 40)).count == AuthValidator.maxNameLength)
        #expect(AuthValidator.clampedName(String(repeating: "👨‍👩‍👧", count: 30)).unicodeScalars.count <= AuthValidator.maxNameScalars)
        #expect(AuthValidator.normalizedName(AuthValidator.clampedName(" Mike  Smith ")) == "Mike Smith")
    }
    
    @Test func nameScreenTitleFollowsTheSavedName() {
        #expect(NameAction(name: nil) == .add)
        #expect(NameAction(name: "Mike") == .change)
        #expect(NameAction.add.title != NameAction.change.title)
    }
}
