//
//  KeyedCacheTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
struct KeyedCacheTests {
    @Test func valueIsRebuiltOnlyWhenTheKeyChanges() {
        let cache = KeyedCache<Int>()
        var builds = 0
        let make = { () -> Int in
            builds += 1
            return builds
        }
        
        #expect(cache.value(for: [1, "RUB"], make: make) == 1)
        #expect(cache.value(for: [1, "RUB"], make: make) == 1)
        #expect(cache.value(for: [2, "RUB"], make: make) == 2)
        #expect(cache.value(for: [2, "USD"], make: make) == 3)
        #expect(builds == 3)
    }
    
    @Test func emptyValueIsStillCached() {
        let cache = KeyedCache<[Int]>()
        var builds = 0
        
        _ = cache.value(for: [1]) { builds += 1; return [] }
        _ = cache.value(for: [1]) { builds += 1; return [] }
        
        #expect(builds == 1)
    }
}
