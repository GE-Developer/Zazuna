//
//  Until.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Observation

@MainActor
func until(_ isMet: () -> Bool) async {
    while !Task.isCancelled {
        let (changes, change) = AsyncStream.makeStream(of: Void.self)
        let isDone = withObservationTracking(isMet) { change.yield() }
        guard !isDone else { return }
        
        for await _ in changes { break }
    }
}
