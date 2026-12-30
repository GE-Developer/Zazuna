//
//  CardChipLabel.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct CardChipLabel: View {
    @Environment(\.isEnabled) private var isEnabled
    
    let title: String
    var image: Image?
    
    var body: some View {
        content
            .cardChipShape()
            .foregroundStyle(Color.zazuna.mainText)
            .background(Color.zazuna.background, in: .rect(cornerRadius: Metrics.hitTarget / 2))
    }
}

// MARK: - Builder
extension CardChipLabel {
    private var content: some View {
        HStack(spacing: Metrics.labelGap) {
            Text(title)
            
            image?
                .font(.caption.weight(.semibold))
                .foregroundStyle(Color.zazuna.secondaryText)
                .animation(.feedback) { $0.opacity(isEnabled ? 1 : 0) }
                .accessibilityHidden(true)
        }
    }
}
