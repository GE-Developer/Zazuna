//
//  OrbitPoint.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct OrbitPoint: Equatable {
    let x: Double
    let y: Double
    
    var isInFront: Bool { y > 0 }
    var scale: Double { 0.85 + 0.2 * y }
    var opacity: Double { 0.75 + 0.25 * y }
    
    private static let period: TimeInterval = 24
    
    init(index: Int, count: Int, time: TimeInterval) {
        let angle = 2 * .pi * (time / Self.period + Double(index) / Double(count))
        x = cos(angle)
        y = sin(angle)
    }
}
