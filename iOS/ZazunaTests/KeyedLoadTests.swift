//
//  KeyedLoadTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
@Suite(.timeLimit(.minutes(5)))
struct KeyedLoadTests {
    @Test func movedKeyLoadsAgainAndReturnsTheNewKey() async {
        var revision = 0
        var attempts = 0
        
        let loaded = await KeyedLoad.value(key: { [revision] }, load: {
            attempts += 1
            if attempts == 1 {
                revision += 1
            }
            return attempts
        })
        
        #expect(attempts == 2)
        #expect(loaded?.key == [1])
        #expect(loaded?.value == 2)
    }
    
    @Test func failedLoadGivesNothingAndLoadsNoMore() async {
        var attempts = 0
        
        let loaded = await KeyedLoad.value(key: { [attempts] }, load: { () async throws -> Int in
            attempts += 1
            throw CocoaError(.fileReadUnknown)
        })
        
        #expect(loaded == nil)
        #expect(attempts == 1)
    }
    
    @Test func cancelledDuringTheLoadGivesNothing() async {
        let outcome = await countingLoad(cancelsItself: true).value
        
        #expect(!outcome.isLoaded)
        #expect(outcome.attempts == 1)
    }
    
    @Test func cancelledBeforeTheLoadNeverLoads() async {
        let task = countingLoad(cancelsItself: false)
        task.cancel()
        let outcome = await task.value
        
        #expect(!outcome.isLoaded)
        #expect(outcome.attempts == 0)
    }
    
    private func countingLoad(cancelsItself: Bool) -> Task<(isLoaded: Bool, attempts: Int), Never> {
        Task {
            var attempts = 0
            let loaded = await KeyedLoad.value(key: { [0] }, load: {
                attempts += 1
                if cancelsItself {
                    cancelCurrentTask()
                }
                return attempts
            })
            return (loaded != nil, attempts)
        }
    }
    
    private func cancelCurrentTask() {
        withUnsafeCurrentTask { task in
            guard let task else { return }
            task.cancel()
        }
    }
}
