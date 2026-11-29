//
//  PolyFace.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct PolyFace: Equatable {
    let points: [SIMD2<Double>]
    let tone: Int
    let shade: Double
    let opacity: Double
}
