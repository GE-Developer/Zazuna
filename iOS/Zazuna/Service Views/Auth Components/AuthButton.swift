//
//  AuthButton.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct AuthButton: View {
    let title: String
    var isLoading = false
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            label
        }
        .buttonStyle(AuthButtonStyle())
        .pointerHighlight(.rect(cornerRadius: Metrics.controlRadius))
        .allowsHitTesting(!isLoading)
        .accessibilityLabel(title)
    }
}

// MARK: - Builder
extension AuthButton {
    private var label: some View {
        Text(title)
            .opacity(isLoading ? 0 : 1)
            .overlay {
                if isLoading {
                    ProgressView()
                        .tint(Color.zazuna.onAccent)
                }
            }
    }
}

private struct AuthButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        AuthButtonLabel(configuration: configuration)
    }
}

private struct AuthButtonLabel: View {
    @Environment(\.isEnabled) private var isEnabled
    @ScaledMetric(relativeTo: .title3) private var height = Metrics.controlHeight
    
    let configuration: ButtonStyleConfiguration
    
    var body: some View {
        configuration.label
            .font(.title3.weight(.medium))
            .foregroundStyle(Color.zazuna.onAccent)
            .lineLimit(1)
            .minimumScaleFactor(Metrics.captionScale)
            .padding(.horizontal, Metrics.spaceL)
            .frame(maxWidth: .infinity, minHeight: height)
            .background(Color.zazuna.accent, in: .rect(cornerRadius: Metrics.controlRadius))
            .contentShape(.rect(cornerRadius: Metrics.controlRadius))
            .opacity(opacity)
    }
    
    private var opacity: Double {
        if !isEnabled { return Metrics.disabledOpacity }
        return configuration.isPressed ? Metrics.pressedFillOpacity : 1
    }
}
