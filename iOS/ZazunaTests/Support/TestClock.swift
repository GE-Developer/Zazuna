//
//  TestClock.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class TestClock {
    var now: Date {
        Usage.now.addingTimeInterval(elapsed / .seconds(1))
    }
    
    private var elapsed: Duration = .zero
    private var sleeps: [UUID: Duration] = [:]
    
    func sleep(for duration: Duration) async throws {
        let id = UUID()
        let end = elapsed + duration
        sleeps[id] = duration
        await until { elapsed >= end }
        sleeps[id] = nil
        try Task.checkCancellation()
    }
    
    func advance(by duration: Duration) {
        elapsed += duration
    }
    
    func waitForSleep(of duration: Duration) async {
        await until { sleeps.values.contains(duration) }
    }
    
    func waitUntilNobodySleeps() async {
        await until { sleeps.isEmpty }
    }
}
