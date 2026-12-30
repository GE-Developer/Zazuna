//
//  TurnStatusRow.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct TurnStatusRow: View {
    let title: String
    
    var body: some View {
        content
            .accessibilityElement(children: .combine)
    }
}

// MARK: - Builder
extension TurnStatusRow {
    private var content: some View {
        MessageBubble {
            HStack(spacing: Metrics.iconSpacing) {
                ProgressView()
                    .tint(Color.zazuna.secondaryText)
                
                Text(title)
                    .font(.subheadline)
                    .foregroundStyle(Color.zazuna.secondaryText)
                    .multilineTextAlignment(.leading)
                    .contentTransition(.opacity)
                    .animation(.feedback, value: title)
            }
        }
    }
}
