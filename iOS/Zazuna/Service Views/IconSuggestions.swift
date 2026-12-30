//
//  IconSuggestions.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct IconSuggestions: View {
    let suggestions: [IconSuggestion]
    let name: String
    let colorHex: String?
    
    @Binding var selection: PaymentIcon
    
    private let size: CGFloat = 44
    
    var body: some View {
        ChipScroller(edge: .card, spacing: Metrics.spaceM) {
            ForEach(suggestions) { button($0) }
        }
        .padding(.horizontal, -Metrics.selectionBorder * 2)
    }
}

// MARK: - Builder
extension IconSuggestions {
    private func button(_ suggestion: IconSuggestion) -> some View {
        SelectableIcon(
            title: suggestion.name,
            size: size,
            isSelected: suggestion.icon == selection,
            action: { selection = suggestion.icon }
        ) {
            PaymentIconView(name: name, colorHex: colorHex, icon: suggestion.icon, size: size)
        }
        .padding(.vertical, Metrics.selectionBorder / 2)
    }
}
