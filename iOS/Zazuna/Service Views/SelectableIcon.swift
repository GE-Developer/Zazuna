//
//  SelectableIcon.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct SelectableIcon<Icon: View>: View {
    let title: String
    let size: CGFloat
    let isSelected: Bool
    let action: () -> Void
    
    @ViewBuilder let icon: Icon
    
    var body: some View {
        Button(action: action) {
            content
        }
        .buttonStyle(.pressable)
        .pointerHighlight(ring)
        .accessibilityLabel(title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

// MARK: - Builder
extension SelectableIcon {
    private var content: some View {
        icon
            .frame(width: size, height: size)
            .background(Color.zazuna.background, in: tile)
            .padding(Metrics.selectionBorder * 2)
            .contentShape(.rect)
            .overlay {
                ring.stroke(isSelected ? Color.zazuna.accent : Color.zazuna.clear, lineWidth: Metrics.selectionBorder)
            }
    }
}

// MARK: - Logic
extension SelectableIcon {
    private var tile: RoundedRectangle {
        RoundedRectangle(cornerRadius: size * Metrics.symbolCornerShare, style: .continuous)
    }
    
    private var ring: RoundedRectangle {
        RoundedRectangle(cornerRadius: size * Metrics.symbolCornerShare + Metrics.selectionBorder * 2, style: .continuous)
    }
}
