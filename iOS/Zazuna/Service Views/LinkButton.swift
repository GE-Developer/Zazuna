//
//  LinkButton.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct LinkButton: View {
    @Environment(\.isEnabled) private var isEnabled
    
    let title: String
    let action: @MainActor () -> Void
    
    var body: some View {
        Button(action: action) {
            label
        }
        .buttonStyle(.pressableText)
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
                .accessibilityHidden(true)
        }
        .font(.subheadline.weight(.medium))
        .foregroundStyle(isEnabled ? Color.zazuna.accent : Color.zazuna.tertiaryText)
        .frame(minHeight: Metrics.hitTarget)
        .contentShape(.rect)
    }
}
