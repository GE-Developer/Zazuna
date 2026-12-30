//
//  EndedPaymentTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
struct EndedPaymentTests {
    @Test func finishedPaymentHasNoNextDate() {
        let factory = PaymentItemFactory()
        let ended = Fixture.payment(first: "2026-01-15", last: "2026-06-15")
        let running = Fixture.payment(first: "2026-01-15")
        let today = Fixture.day("2026-11-27")
        
        #expect(factory.nextDueDate(of: ended, today: today) == nil)
        #expect(factory.nextDueDate(of: running, today: today) == Fixture.day("2026-12-15"))
        #expect(factory.item(for: ended, today: today).dueDate == nil)
        #expect(factory.item(for: running, today: today).dueDate == Fixture.day("2026-12-15"))
    }
}
