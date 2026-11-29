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
    let isLoading: Bool
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            content
        }
        .buttonStyle(.plain)
        .pointerHighlight(.capsule)
        .opacity(isEnabled || isLoading ? 1 : 0.5)
    }
}

// MARK: - Builder
extension PremiumButton {
    private var content: some View {
        ZStack {
            Text(title)
                .font(.headline)
                .multilineTextAlignment(.center)
                .opacity(isLoading ? 0 : 1)
            
            if isLoading {
                ProgressView()
                    .tint(Color.zazuna.white)
            }
        }
        .foregroundStyle(Color.zazuna.white)
        .padding(.horizontal)
        .frame(maxWidth: .infinity, minHeight: 56)
        .background(Gradient.premiumFill, in: .capsule)
    }
}
