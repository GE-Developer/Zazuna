//
//  LinkButtonStyle.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct LinkButtonStyle: ButtonStyle {
    var isSubtle = false
    
    func makeBody(configuration: Configuration) -> some View {
        LinkButtonLabel(configuration: configuration, isSubtle: isSubtle)
    }
}

private struct LinkButtonLabel: View {
    @Environment(\.isEnabled) private var isEnabled
    
    let configuration: ButtonStyleConfiguration
    let isSubtle: Bool
    
    var body: some View {
        configuration.label
            .font(isSubtle ? .footnote.weight(.medium) : .subheadline.weight(.medium))
            .foregroundStyle(color)
            .multilineTextAlignment(.center)
            .frame(minHeight: Metrics.hitTarget)
            .contentShape(.rect)
            .pressFeedback(configuration.isPressed, scale: 1)
    }
}

// MARK: - Logic
extension LinkButtonLabel {
    private var color: Color {
        if !isEnabled { return Color.zazuna.tertiaryText }
        return isSubtle ? Color.zazuna.secondaryText : Color.zazuna.accent
    }
}
