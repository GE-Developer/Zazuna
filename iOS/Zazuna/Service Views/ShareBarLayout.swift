//
//  ShareBarLayout.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct ShareBarLayout: Layout {
    let fractions: [Double]
    let gap: CGFloat
    let minSegment: CGFloat
    
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) -> CGSize {
        CGSize(width: proposal.width ?? 0, height: proposal.height ?? 0)
    }
    
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) {
        var x = bounds.minX
        
        for (subview, width) in zip(subviews, widths(in: bounds.width, count: subviews.count)) {
            subview.place(at: CGPoint(x: x, y: bounds.minY), proposal: ProposedViewSize(width: width, height: bounds.height))
            x += width + gap
        }
    }
}

// MARK: - Logic
extension ShareBarLayout {
    private func widths(in total: CGFloat, count: Int) -> [CGFloat] {
        guard count > 0 else { return [] }
        
        let available = max(total - gap * CGFloat(count - 1), 0)
        let parts = fractions.prefix(count).map { CGFloat($0) }
        let small = parts.filter { available * $0 < minSegment }.count
        let large = parts.filter { available * $0 >= minSegment }.reduce(0, +)
        
        return parts.map { part in
            guard available * part >= minSegment, large > 0 else { return minSegment }
            return (available - minSegment * CGFloat(small)) * part / large
        }
    }
}
