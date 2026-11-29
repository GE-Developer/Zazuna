//
//  SmokeTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

struct SmokeTests {
    @Test func calendarIsGregorian() {
        #expect(Calendar.zazuna.identifier == .gregorian)
    }
}
