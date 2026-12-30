//
//  ScrollToLatestButton.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct ScrollToLatestButton: View {
    let title: String
    let action: @MainActor () -> Void
    
    var body: some View {
        Button(action: action) {
            label
        }
        .buttonStyle(.pressable)
        .pointerHighlight(.circle)
        .accessibilityLabel(title)
    }
}

// MARK: - Builder
extension ScrollToLatestButton {
    @ViewBuilder
    private var label: some View {
        #if compiler(>=6.2)
        if #available(iOS 26, *) {
            icon
                .glassEffect(.regular.interactive(), in: .circle)
        } else {
            icon
                .background(.regularMaterial, in: .circle)
        }
        #else
        icon
            .background(.regularMaterial, in: .circle)
        #endif
    }
    
    private var icon: some View {
        Image.system.scrollDown
            .font(.body.weight(.semibold))
            .foregroundStyle(Color.zazuna.mainText)
            .frame(width: Metrics.hitTarget, height: Metrics.hitTarget)
            .contentShape(.circle)
    }
}
