//
//  LinkButton.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct LinkButton: View {
    let title: String
    var font = Font.subheadline.weight(.medium)
    var color = Color.zazuna.accent
    var chevronColor: Color?
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            label
        }
        .buttonStyle(.plain)
        .pointerHighlight(.capsule)
    }
}

// MARK: - Builder
extension LinkButton {
    private var label: some View {
        HStack(spacing: 3) {
            Text(title)
                .multilineTextAlignment(.leading)
            
            Image.system.chevron
                .font(.caption.weight(.bold))
                .foregroundStyle(chevronColor ?? color)
                .accessibilityHidden(true)
        }
        .font(font)
        .foregroundStyle(color)
        .frame(minHeight: Metrics.hitTarget)
        .contentShape(.rect)
    }
}
