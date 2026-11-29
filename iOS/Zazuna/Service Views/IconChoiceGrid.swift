//
//  IconChoiceGrid.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct IconChoiceGrid<Icon: Identifiable & Hashable, Glyph: View>: View {
    let icons: [Icon]
    let title: (Icon) -> String
    
    @Binding var selection: Icon
    
    @ViewBuilder let glyph: (Icon, CGFloat) -> Glyph
    
    private let size: CGFloat = 36
    
    var body: some View {
        LazyVGrid(columns: columns, spacing: 6) {
            ForEach(icons, content: button)
        }
    }
}

// MARK: - Builder
extension IconChoiceGrid {
    private func button(_ icon: Icon) -> some View {
        SelectableIcon(
            title: title(icon),
            size: size,
            isSelected: icon == selection,
            action: { selection = icon }
        ) {
            glyph(icon, size)
        }
    }
}

// MARK: - Logic
extension IconChoiceGrid {
    private var columns: [GridItem] {
        [GridItem(.adaptive(minimum: Metrics.hitTarget), spacing: 6)]
    }
}
