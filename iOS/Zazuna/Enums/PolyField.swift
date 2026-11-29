//
//  PolyField.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

enum PolyField: Hashable {
    case screen
    case paywall
    case widget
    
    func intensity(x: Double, y: Double) -> Double {
        switch self {
        case .screen:
            let topRight = glow(x: x, y: y, center: SIMD2(1, 0.19), spread: SIMD2(0.22, 0.025))
            let topLeft = 0.3 * glow(x: x, y: y, center: SIMD2(0, 0.05), spread: SIMD2(0.2, 0.02))
            let bottom = band(y, from: 0.74, power: 1.3) * 0.95
            return min(0.035 + max(topRight, topLeft, bottom), 1)
        case .paywall:
            let top = glow(x: x, y: y, center: SIMD2(0.5, 0.17), spread: SIMD2(0.18, 0.03))
            let bottom = band(y, from: 0.7, power: 1.4) * 0.85
            return min(0.07 + 0.95 * max(top, bottom), 1)
        case .widget:
            let corner = glow(x: x, y: y, center: SIMD2(1, 0), spread: SIMD2(0.3, 0.12))
            return 0.6 * min(0.035 + corner, 1)
        }
    }
    
    private func glow(x: Double, y: Double, center: SIMD2<Double>, spread: SIMD2<Double>) -> Double {
        exp(-(pow(x - center.x, 2) / spread.x + pow(y - center.y, 2) / spread.y))
    }
    
    private func band(_ y: Double, from start: Double, power: Double) -> Double {
        pow(min(max((y - start) / (1 - start), 0), 1), power)
    }
}
