//
//  PressFeedbackModifier.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct PressFeedbackModifier: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    
    let isPressed: Bool
    let scale: CGFloat
    
    func body(content: Content) -> some View {
        content
            .animation(isPressed ? .press : .release) { view in
                view
                    .scaleEffect(isPressed && !reduceMotion ? scale : 1)
                    .opacity(isPressed ? Metrics.pressedFillOpacity : 1)
            }
    }
}

extension View {
    func pressFeedback(_ isPressed: Bool, scale: CGFloat = Metrics.pressScale) -> some View {
        modifier(PressFeedbackModifier(isPressed: isPressed, scale: scale))
    }
}
