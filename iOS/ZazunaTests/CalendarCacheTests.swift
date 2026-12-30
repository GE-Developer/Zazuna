//
//  CalendarCacheTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

struct CalendarCacheTests {
    @Test func zazunaEqualsAFreshCalendar() {
        var fresh = Calendar(identifier: .gregorian)
        fresh.timeZone = .current
        fresh.locale = .current
        fresh.firstWeekday = Calendar.current.firstWeekday
        let cached = Calendar.zazuna
        
        #expect(cached.identifier == fresh.identifier)
        #expect(cached.timeZone == fresh.timeZone)
        #expect(cached.locale == fresh.locale)
        #expect(cached.firstWeekday == fresh.firstWeekday)
    }
    
    @Test func concurrentReadsAgree() async {
        let moment = Date(timeIntervalSince1970: 1_797_244_920)
        let expected = Calendar.zazuna.dayString(from: moment)
        
        let days = await withTaskGroup(of: String.self) { group in
            for _ in 0..<100 {
                group.addTask { Calendar.zazuna.dayString(from: moment) }
            }
            
            var results: [String] = []
            for await day in group {
                results.append(day)
            }
            return results
        }
        
        #expect(days.count == 100)
        #expect(Set(days) == [expected])
    }
}
