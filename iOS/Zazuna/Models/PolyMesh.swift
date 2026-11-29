//
//  PolyMesh.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation
import os

struct PolyMesh: Equatable {
    let faces: [PolyFace]
    
    static let assemblyDuration: TimeInterval = 1.2
    
    private static let breathing = 0.2
    private static let assemblyWave = 0.6
    private static let cell = SIMD2(78.0, 94.0)
    private static let minimumCells = 3
    private static let blueprints = OSAllocatedUnfairLock(initialState: [PolyGrid: PolyBlueprint]())
    
    init(width: Double, height: Double, field: PolyField = .screen, time: TimeInterval, assembly: Double = 1) {
        let blueprint = Self.blueprint(for: PolyGrid(
            columns: Self.cells(width, per: Self.cell.x),
            rows: Self.cells(height, per: Self.cell.y),
            field: field
        ))
        let vertices = blueprint.vertices.map { $0.position(at: time) }
        
        faces = blueprint.triangles.map { triangle in
            let progress = Self.progress(of: triangle, assembly: assembly)
            let points = triangle.corners.map { vertices[$0] }
            let center = points.reduce(.zero, +) / 3
            let scale = 0.3 + 0.7 * progress
            let breath = 1 + Self.breathing * sin(2 * .pi * (time / triangle.breathPeriod + triangle.breathPhase))
            
            return PolyFace(
                points: points.map { center + ($0 - center) * scale },
                tone: triangle.tone,
                shade: triangle.shade,
                opacity: triangle.opacity * breath * progress
            )
        }
    }
    
    static func assembly(since start: Date, at date: Date) -> Double {
        min(max(date.timeIntervalSince(start) / assemblyDuration, 0), 1)
    }
    
    private static func cells(_ length: Double, per size: Double) -> Int {
        guard length.isFinite, length > 0 else { return minimumCells }
        return max(minimumCells, Int((length / size).rounded(.up)))
    }
    
    private static func blueprint(for grid: PolyGrid) -> PolyBlueprint {
        blueprints.withLock { cache in
            if let blueprint = cache[grid] { return blueprint }
            let blueprint = PolyBlueprint(grid: grid)
            cache[grid] = blueprint
            return blueprint
        }
    }
    
    private static func progress(of triangle: PolyTriangle, assembly: Double) -> Double {
        guard assembly < 1 else { return 1 }
        let local = min(max((assembly - triangle.delay * assemblyWave) / (1 - assemblyWave), 0), 1)
        return 1 - pow(1 - local, 3)
    }
}

private struct PolyGrid: Hashable {
    let columns: Int
    let rows: Int
    let field: PolyField
}

private struct PolyBlueprint {
    let vertices: [PolyVertex]
    let triangles: [PolyTriangle]
    
    private static let jitter = 0.32
    private static let swing = 0.15
    private static let seed: UInt64 = 7
    
    init(grid: PolyGrid) {
        var random = SeededGenerator(seed: Self.seed)
        let columns = grid.columns + 1
        let rows = grid.rows + 1
        let cell = SIMD2(1 / Double(grid.columns), 1 / Double(grid.rows))
        
        let vertices = (0..<rows).flatMap { row in
            (0..<columns).map { column in
                let free = SIMD2<Double>(
                    column == 0 || column == columns - 1 ? 0 : 1,
                    row == 0 || row == rows - 1 ? 0 : 1
                )
                let offset = SIMD2(
                    Double.random(in: -Self.jitter...Self.jitter, using: &random),
                    Double.random(in: -Self.jitter...Self.jitter, using: &random)
                )
                
                return PolyVertex(
                    base: SIMD2(Double(column), Double(row)) * cell + offset * cell * free,
                    swing: cell * free * Self.swing,
                    period: Double.random(in: 17...29, using: &random),
                    phase: Double.random(in: 0..<1, using: &random)
                )
            }
        }
        
        let quads = (0..<grid.rows).flatMap { row in
            (0..<grid.columns).map { column in row * columns + column }
        }
        
        triangles = quads.flatMap { topLeft -> [[Int]] in
            let topRight = topLeft + 1
            let bottomLeft = topLeft + columns
            let bottomRight = bottomLeft + 1
            
            return Bool.random(using: &random)
                ? [[topLeft, topRight, bottomRight], [topLeft, bottomRight, bottomLeft]]
                : [[topLeft, topRight, bottomLeft], [topRight, bottomRight, bottomLeft]]
        }
        .map { corners in
            let center = corners.map { vertices[$0].base }.reduce(.zero, +) / 3
            return PolyTriangle(corners: corners, center: center, field: grid.field, random: &random)
        }
        
        self.vertices = vertices
    }
}

private struct PolyVertex {
    let base: SIMD2<Double>
    let swing: SIMD2<Double>
    let period: Double
    let phase: Double
    
    func position(at time: TimeInterval) -> SIMD2<Double> {
        let angle = 2 * .pi * (time / period + phase)
        return base + swing * SIMD2(cos(angle), sin(angle))
    }
}

private struct PolyTriangle {
    let corners: [Int]
    let tone: Int
    let shade: Double
    let opacity: Double
    let breathPeriod: Double
    let breathPhase: Double
    let delay: Double
    
    init(corners: [Int], center: SIMD2<Double>, field: PolyField, random: inout SeededGenerator) {
        self.corners = corners
        
        let x = center.x
        let y = center.y
        
        if y < 0.45 {
            tone = Double.random(in: 0..<1, using: &random) < 0.72 ? 0 : 1
        } else if x < 0.55, Double.random(in: 0..<1, using: &random) < 0.6 {
            tone = 2
        } else {
            tone = Double.random(in: 0..<1, using: &random) < 0.6 ? 1 : 0
        }
        
        let light = Double.random(in: -1...1, using: &random) + 0.35 * (0.5 - x) + 0.25 * (0.5 - y)
        shade = min(max(light, -1), 1)
        opacity = field.intensity(x: x, y: y) * Double.random(in: 0.72...1, using: &random)
        breathPeriod = Double.random(in: 9...15, using: &random)
        breathPhase = Double.random(in: 0..<1, using: &random)
        
        let distance = ((1 - x) * (1 - x) + y * y).squareRoot() / sqrt(2)
        delay = min(distance * 0.85 + Double.random(in: 0...0.15, using: &random), 1)
    }
}

private struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64
    
    init(seed: UInt64) {
        state = seed
    }
    
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var value = state
        value = (value ^ (value >> 30)) &* 0xBF58_476D_1CE4_E5B9
        value = (value ^ (value >> 27)) &* 0x94D0_49BB_1331_11EB
        return value ^ (value >> 31)
    }
}
