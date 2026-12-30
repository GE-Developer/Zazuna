//
//  CardAgeLine.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct CardAgeLine: View {
    let text: String
    let title: String
    let action: () -> Void
    
    var body: some View {
        content
    }
}

// MARK: - Builder
extension CardAgeLine {
    private var content: some View {
        AdaptiveStack {
            Text(text)
                .font(.footnote)
                .foregroundStyle(Color.zazuna.secondaryText)
        } trailing: {
            Button(title, action: action)
                .linkButtonStyle()
                .pointerHighlight(.capsule)
        }
    }
}
