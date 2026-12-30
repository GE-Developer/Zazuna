//
//  CascadeClock.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
final class CascadeClock {
    private var key: AnyHashable?
    private var start = Date.distantPast
    private var count = 0
    
    private let window: TimeInterval = 0.35
    private let delays: [Double] = [0, 0.05, 0.09, 0.12, 0.15, 0.17, 0.19, 0.21]
    
    func isPending(for key: AnyHashable, at date: Date = AppDependencies.now) -> Bool {
        key != self.key || date.timeIntervalSince(start) < window
    }
    
    func begin(_ key: AnyHashable, at date: Date = AppDependencies.now) {
        guard key != self.key else { return }
        
        self.key = key
        start = date
        count = 0
    }
    
    func delay(for key: AnyHashable, at date: Date = AppDependencies.now) -> Double? {
        begin(key, at: date)
        
        guard date.timeIntervalSince(start) < window else { return nil }
        
        defer { count += 1 }
        return delays[min(count, delays.count - 1)]
    }
}
