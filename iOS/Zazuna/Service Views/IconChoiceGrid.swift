//
//  IconChoiceGrid.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct IconChoiceGrid<Icon: Identifiable & Hashable, Glyph: View>: View {
    let icons: [Icon]
    let title: (Icon) -> String
    
    @Binding var selection: Icon
    
    @ViewBuilder let glyph: (Icon, CGFloat) -> Glyph
    
    private let size: CGFloat = 36
    
    var body: some View {
        JustifiedGrid(minSpacing: Metrics.spaceXS) {
            ForEach(icons) { button($0) }
        }
        .padding(.horizontal, -Metrics.selectionBorder * 2)
        .padding(.vertical, Metrics.selectionBorder / 2)
    }
}

// MARK: - Builder
extension IconChoiceGrid {
    private func button(_ icon: Icon) -> some View {
        SelectableIcon(
            title: title(icon),
            size: size,
            isSelected: icon == selection,
            action: { selection = icon }
        ) {
            glyph(icon, size)
        }
    }
}

private struct JustifiedGrid: Layout {
    let minSpacing: CGFloat
    
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) -> CGSize {
        grid(width: proposal.width, subviews: subviews).size
    }
    
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) {
        let grid = grid(width: bounds.width, subviews: subviews)
        
        for index in subviews.indices {
            let origin = CGPoint(
                x: bounds.minX + CGFloat(index % grid.columns) * (grid.tile + grid.spacing),
                y: bounds.minY + CGFloat(index / grid.columns) * (grid.tile + grid.spacing)
            )
            subviews[index].place(at: origin, proposal: ProposedViewSize(width: grid.tile, height: grid.tile))
        }
    }
}

// MARK: - Logic
extension JustifiedGrid {
    private func grid(width: CGFloat?, subviews: Subviews) -> (tile: CGFloat, columns: Int, spacing: CGFloat, size: CGSize) {
        let tile = subviews.first?.sizeThatFits(.unspecified).width ?? 0
        let count = CGFloat(subviews.count)
        let oneRow = count * tile + max(count - 1, 0) * minSpacing
        let available = width.flatMap { $0.isFinite ? $0 : nil } ?? oneRow
        let columns = max(1, Int((available + minSpacing) / (tile + minSpacing)))
        let spacing = columns > 1 ? (available - CGFloat(columns) * tile) / CGFloat(columns - 1) : 0
        let rows = (subviews.count + columns - 1) / columns
        let height = CGFloat(rows) * tile + CGFloat(max(rows - 1, 0)) * spacing
        return (tile, columns, spacing, CGSize(width: available, height: height))
    }
}
