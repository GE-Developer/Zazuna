//
//  TitleValueLayout.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct TitleValueLayout: Layout {
    let valueShare: CGFloat
    
    private let spacing = Metrics.spaceS
    
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) -> CGSize {
        let width = proposal.width ?? idealWidth(of: subviews)
        let proposals = proposals(for: subviews, width: width)
        let heights = zip(subviews, proposals).map { $0.sizeThatFits($1).height }
        return CGSize(width: width, height: heights.max() ?? 0)
    }
    
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) {
        let proposals = proposals(for: subviews, width: bounds.width)
        
        for (index, (subview, proposal)) in zip(subviews, proposals).enumerated() {
            let isTitle = index == 0
            
            subview.place(
                at: CGPoint(x: isTitle ? bounds.minX : bounds.maxX, y: bounds.midY),
                anchor: isTitle ? .leading : .trailing,
                proposal: proposal
            )
        }
    }
}

// MARK: - Logic
extension TitleValueLayout {
    private func proposals(for subviews: Subviews, width: CGFloat) -> [ProposedViewSize] {
        guard let title = subviews.first else { return [] }
        guard subviews.count > 1 else { return [ProposedViewSize(width: width, height: nil)] }
        
        let free = width - title.sizeThatFits(.unspecified).width - spacing
        let valueLimit = ProposedViewSize(width: min(width, max(width * valueShare, free)), height: nil)
        let rest = width - subviews[1].sizeThatFits(valueLimit).width - spacing
        
        return [ProposedViewSize(width: max(0, rest), height: nil), valueLimit]
    }
    
    private func idealWidth(of subviews: Subviews) -> CGFloat {
        subviews.map { $0.sizeThatFits(.unspecified).width }.reduce(spacing, +)
    }
}
