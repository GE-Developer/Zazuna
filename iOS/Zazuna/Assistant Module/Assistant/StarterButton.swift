//
//  StarterButton.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct StarterButton: View {
    @Environment(\.isEnabled) private var isEnabled
    
    let title: String
    let action: @MainActor () -> Void
    
    var body: some View {
        Button(action: action) {
            label
        }
        .buttonStyle(.pressableWide)
        .pointerHighlight(.rect)
    }
}

// MARK: - Builder
extension StarterButton {
    private var label: some View {
        Text(title)
            .foregroundStyle(isEnabled ? Color.zazuna.accentStrong : Color.zazuna.tertiaryText)
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, minHeight: Metrics.hitTarget, alignment: .leading)
            .padding(.horizontal, Metrics.cardInset)
            .padding(.vertical, Metrics.spaceS)
            .contentShape(.rect)
    }
}
