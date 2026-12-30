//
//  FacetFinish.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct FacetFinish: View {
    @Environment(\.colorSchemeContrast) private var contrast
    
    var body: some View {
        content
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

// MARK: - Builder
extension FacetFinish {
    @ViewBuilder
    private var content: some View {
        if contrast == .standard {
            Canvas { [ink = Color.zazuna.facetInk, cell = Metrics.facetCell] context, size in
                let pattern = FacetPattern(width: size.width, height: size.height, cell: cell)
                
                for facet in pattern.facets {
                    let path = Path { path in
                        path.addLines(facet.points.map { CGPoint(x: $0.x, y: $0.y) })
                        path.closeSubpath()
                    }
                    context.fill(path, with: .color(ink.opacity(facet.opacity)))
                }
            }
        }
    }
}
