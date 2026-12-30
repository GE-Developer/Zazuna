//
//  FacetPattern.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct FacetPattern: Equatable {
    let facets: [Facet]
    
    private static let jitter = 0.22
    private static let lightest = 0.03
    private static let darkest = 0.12
    
    init(width: Double, height: Double, cell: Double) {
        guard width.isFinite, height.isFinite, width > 0, height > 0, cell > 0 else {
            facets = []
            return
        }
        
        let columns = max(1, Int((width / cell).rounded(.up)))
        let rows = max(1, Int((height / cell).rounded(.up)))
        
        func point(_ column: Int, _ row: Int) -> SIMD2<Double> {
            let shiftsX = column > 0 && column < columns
            let shiftsY = row > 0 && row < rows
            let dx = shiftsX ? (Self.noise(column, row, 1) * 2 - 1) * Self.jitter * cell : 0
            let dy = shiftsY ? (Self.noise(column, row, 2) * 2 - 1) * Self.jitter * cell : 0
            return SIMD2(Double(column) * cell + dx, Double(row) * cell + dy)
        }
        
        var facets: [Facet] = []
        facets.reserveCapacity(columns * rows * 2)
        
        for row in 0..<rows {
            for column in 0..<columns {
                let topLeft = point(column, row)
                let topRight = point(column + 1, row)
                let bottomLeft = point(column, row + 1)
                let bottomRight = point(column + 1, row + 1)
                let halves = (column + row).isMultiple(of: 2)
                    ? [[topLeft, topRight, bottomRight], [topLeft, bottomRight, bottomLeft]]
                    : [[topLeft, topRight, bottomLeft], [topRight, bottomRight, bottomLeft]]
                
                for (index, points) in halves.enumerated() {
                    let opacity = Self.lightest + Self.noise(column, row, 3 + index) * (Self.darkest - Self.lightest)
                    facets.append(Facet(points: points, opacity: opacity))
                }
            }
        }
        
        self.facets = facets
    }
    
    private static func noise(_ x: Int, _ y: Int, _ salt: Int) -> Double {
        var hash = UInt64(truncatingIfNeeded: x &* 374_761_393 &+ y &* 668_265_263 &+ salt &* 1_274_126_177)
        hash = (hash ^ (hash >> 33)) &* 0xff51_afd7_ed55_8ccd
        hash = (hash ^ (hash >> 33)) &* 0xc4ce_b9fe_1a85_ec53
        hash ^= hash >> 33
        return Double(hash >> 11) / Double(UInt64(1) << 53)
    }
}

// MARK: - Facet
extension FacetPattern {
    struct Facet: Equatable {
        let points: [SIMD2<Double>]
        let opacity: Double
    }
}
