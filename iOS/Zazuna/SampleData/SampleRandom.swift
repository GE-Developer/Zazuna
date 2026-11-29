//
//  SampleRandom.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct SampleRandom {
    private var state: UInt64
    
    init(seed: UInt64) {
        state = seed
    }
    
    mutating func int(in range: ClosedRange<Int>) -> Int {
        state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
        let span = UInt64(range.upperBound - range.lowerBound + 1)
        return range.lowerBound + Int((state >> 33) % span)
    }
    
    mutating func money(in range: ClosedRange<Int>) -> Decimal {
        Decimal(int(in: range)) + Decimal(int(in: 0...99)) / 100
    }
}
