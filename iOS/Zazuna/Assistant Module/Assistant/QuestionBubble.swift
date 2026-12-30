//
//  QuestionBubble.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct QuestionBubble: View {
    let item: QuestionItem
    
    var body: some View {
        content
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(item.label)
            .accessibilityAddTraits(.isHeader)
    }
}

// MARK: - Builder
extension QuestionBubble {
    private var content: some View {
        MessageBubble(isTrailing: true, color: Color.zazuna.accentStrong) {
            Text(item.text)
                .textSelection(.enabled)
                .foregroundStyle(Color.zazuna.onAccent)
                .multilineTextAlignment(.leading)
        }
    }
}
