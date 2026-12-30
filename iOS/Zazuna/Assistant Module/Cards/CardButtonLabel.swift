//
//  CardButtonLabel.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct CardButtonLabel: View {
    @Environment(\.isEnabled) private var isEnabled
    
    let title: String
    var image: Image?
    var color = Color.zazuna.accentStrong
    var isProminent = false
    
    var body: some View {
        label
    }
}

// MARK: - Builder
extension CardButtonLabel {
    @ViewBuilder
    private var label: some View {
        if isProminent {
            bar
        } else {
            chip
        }
    }
    
    private var bar: some View {
        content
            .multilineTextAlignment(.center)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(isEnabled ? Color.zazuna.onAccent : Color.zazuna.tertiaryText)
            .padding(.horizontal, Metrics.spaceM)
            .frame(maxWidth: .infinity, minHeight: Metrics.hitTarget)
            .background(isEnabled ? color : Color.zazuna.background, in: .rect(cornerRadius: Metrics.controlRadius))
            .contentShape(.rect(cornerRadius: Metrics.controlRadius))
    }
    
    private var chip: some View {
        content
            .cardChipShape()
            .fontWeight(.semibold)
            .foregroundStyle(isEnabled ? color : Color.zazuna.tertiaryText)
            .background(Color.zazuna.background, in: .rect(cornerRadius: Metrics.hitTarget / 2))
            .contentShape(.rect(cornerRadius: Metrics.hitTarget / 2))
    }
    
    private var content: some View {
        HStack(spacing: Metrics.labelGap) {
            Text(title)
            
            image?
                .font(.caption.weight(.bold))
                .accessibilityHidden(true)
        }
    }
}
