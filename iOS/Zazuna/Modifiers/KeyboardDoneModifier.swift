//
//  KeyboardDoneModifier.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct KeyboardDoneModifier: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    
    let title: String
    let isActive: Bool
    let action: () -> Void
    
    func body(content: Content) -> some View {
        content
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if isActive {
                    bar
                        .transition(.opacity.animation(.zazuna(reduceMotion: reduceMotion)))
                }
            }
    }
}

// MARK: - Builder
extension KeyboardDoneModifier {
    private var bar: some View {
        HStack {
            Spacer(minLength: 0)
            Button(action: action) {
                Text(title)
                    .fontWeight(.semibold)
                    .foregroundStyle(Color.zazuna.mainText)
            }
            .floatingButtonStyle()
            .tint(Color.zazuna.mainText)
        }
        .controlSize(.large)
        .padding(.horizontal)
        .padding(.top, Metrics.barInset)
        .padding(.bottom, Metrics.keyboardGap)
    }
}
