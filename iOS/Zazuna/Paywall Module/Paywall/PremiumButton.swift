//
//  PremiumButton.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct PremiumButton: View {
    @Environment(\.isEnabled) private var isEnabled
    
    let title: String
    var reserved: [String] = []
    let isLoading: Bool
    var isFaceted = false
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            content
        }
        .buttonStyle(.pressableWide)
        .pointerHighlight(.capsule)
        .opacity(isEnabled || isLoading ? 1 : Metrics.disabledOpacity)
    }
}

// MARK: - Builder
extension PremiumButton {
    private var content: some View {
        ZStack {
            ForEach(reserved.filter { $0 != title }, id: \.self) { text in
                label(text)
                    .hidden()
            }
            
            label(title)
                .frame(maxWidth: .infinity)
                .contentTransition(.opacity)
                .animation(.feedback, value: title)
                .opacity(isLoading ? 0 : 1)
            
            if isLoading {
                ProgressView()
                    .tint(Color.zazuna.onAccent)
            }
        }
        .foregroundStyle(Color.zazuna.onAccent)
        .padding(.horizontal)
        .frame(maxWidth: .infinity, minHeight: 56)
        .background { fill }
    }
    
    private var fill: some View {
        Gradient.accent
            .overlay {
                FacetFinish()
                    .animation(.feedback) { $0.opacity(isFaceted ? 1 : 0) }
            }
            .clipShape(.capsule)
    }
    
    private func label(_ text: String) -> some View {
        Text(text)
            .font(.headline)
            .multilineTextAlignment(.center)
            .padding(.vertical, Metrics.spaceS)
    }
}
