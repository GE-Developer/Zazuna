//
//  FollowUpChip.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct FollowUpChip: View {
    @Environment(\.isEnabled) private var isEnabled
    
    let title: String
    let action: @MainActor () -> Void
    
    var body: some View {
        Button(action: action) {
            label
        }
        .buttonStyle(.pressable)
        .pointerHighlight(.rect(cornerRadius: Metrics.cardRadius))
    }
}

// MARK: - Builder
extension FollowUpChip {
    private var label: some View {
        Text(title)
            .cardChipShape()
            .foregroundStyle(isEnabled ? Color.zazuna.mainText : Color.zazuna.tertiaryText)
            .chatSurface()
    }
}
