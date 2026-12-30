//
//  CascadeClockTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
struct CascadeClockTests {
    private let start = Date(timeIntervalSinceReferenceDate: 1_000)
    
    @Test func firstAppearanceCascadesWithGrowingDelays() {
        let clock = CascadeClock()
        let delays = (0..<4).map { clock.delay(for: "subscriptions", at: start.addingTimeInterval(Double($0) * 0.01)) }
        
        #expect(delays == [0, 0.05, 0.09, 0.12])
    }
    
    @Test func delaysStopGrowingAfterTheLastStep() {
        let clock = CascadeClock()
        let delays = (0..<12).compactMap { _ in clock.delay(for: "subscriptions", at: start) }
        
        #expect(delays.count == 12)
        #expect(delays.last == 0.21)
        #expect(delays == delays.sorted())
    }
    
    @Test func rowsAppearingAfterTheWindowDoNotCascade() {
        let clock = CascadeClock()
        _ = clock.delay(for: "subscriptions", at: start)
        let late = start.addingTimeInterval(1)
        
        #expect(clock.delay(for: "subscriptions", at: late) == nil)
        #expect(!clock.isPending(for: "subscriptions", at: late))
    }
    
    @Test func newKeyStartsANewCascade() {
        let clock = CascadeClock()
        _ = clock.delay(for: "subscriptions", at: start)
        _ = clock.delay(for: "subscriptions", at: start)
        let later = start.addingTimeInterval(5)
        
        #expect(clock.isPending(for: "bills", at: later))
        #expect(clock.delay(for: "bills", at: later) == 0)
        #expect(clock.delay(for: "bills", at: later) == 0.05)
    }
    
    @Test func switchingWithNoRowsStillEndsTheCascade() {
        let clock = CascadeClock()
        _ = clock.delay(for: "outflow", at: start)
        clock.begin("income", at: start.addingTimeInterval(5))
        let laterChange = start.addingTimeInterval(20)
        
        #expect(clock.delay(for: "income", at: laterChange) == nil)
    }
    
    @Test func beginningTheSameKeyAgainKeepsTheWindow() {
        let clock = CascadeClock()
        clock.begin("subscriptions", at: start)
        clock.begin("subscriptions", at: start.addingTimeInterval(10))
        
        #expect(!clock.isPending(for: "subscriptions", at: start.addingTimeInterval(10)))
    }
    
    @Test func returningWithTheSameKeyDoesNotCascade() {
        let clock = CascadeClock()
        _ = clock.delay(for: "subscriptions", at: start)
        let back = start.addingTimeInterval(30)
        
        #expect(!clock.isPending(for: "subscriptions", at: back))
        #expect(clock.delay(for: "subscriptions", at: back) == nil)
    }
}
