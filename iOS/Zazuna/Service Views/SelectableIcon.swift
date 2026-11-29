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
        .buttonStyle(.plain)
        .pointerHighlight(shape)
        .accessibilityLabel(title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

// MARK: - Builder
extension SelectableIcon {
    private var content: some View {
        icon
            .frame(width: size, height: size)
            .padding(Metrics.selectionBorder * 2)
            .contentShape(.rect)
            .overlay {
                shape.stroke(isSelected ? Color.zazuna.accent : Color.zazuna.clear, lineWidth: Metrics.selectionBorder)
            }
    }
}

// MARK: - Logic
extension SelectableIcon {
    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: size * 0.3, style: .continuous)
    }
}
