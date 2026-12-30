//
//  AccentSwatch.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct AccentSwatch: View {
    let accent: AccentColor
    let isSelected: Bool
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            content
        }
        .buttonStyle(.pressable)
        .pointerHighlight(.circle)
        .accessibilityLabel(accent.title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

// MARK: - Builder
extension AccentSwatch {
    private var content: some View {
        Circle()
            .fill(Color.zazuna.accent(accent))
            .frame(width: Metrics.hitTarget, height: Metrics.hitTarget)
            .overlay {
                if isSelected {
                    Image.system.checkmark
                        .fontWeight(.bold)
                        .foregroundStyle(Color.zazuna.onAccent)
                }
            }
    }
}
