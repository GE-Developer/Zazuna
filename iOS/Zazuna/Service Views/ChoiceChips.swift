//
//  ChoiceChips.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct ChoiceChips<Item: Identifiable, Trailing: View>: View {
    let items: [Item]
    let title: (Item) -> String
    let image: (Item) -> Image?
    let isSelected: (Item) -> Bool
    let select: (Item) -> Void
    
    @ViewBuilder let trailing: Trailing
    
    var body: some View {
        ChipScroller(edge: .card, items: itemIDs, selected: selectedID) {
            ForEach(items, content: chip)
            trailing
        }
    }
}

// MARK: - Builder
extension ChoiceChips {
    private func chip(_ item: Item) -> some View {
        Button(action: { select(item) }) {
            HStack(spacing: 6) {
                if let image = image(item) {
                    image
                        .accessibilityHidden(true)
                }
                
                Text(title(item))
            }
            .chipShape()
            .foregroundStyle(isSelected(item) ? Color.zazuna.onAccent : Color.zazuna.mainText)
            .background(isSelected(item) ? Color.zazuna.accent : Color.zazuna.background, in: .capsule)
        }
        .buttonStyle(.plain)
        .pointerHighlight(.capsule)
        .accessibilityAddTraits(isSelected(item) ? .isSelected : [])
        .id(item.id)
    }
}

// MARK: - Logic
extension ChoiceChips {
    private var itemIDs: [AnyHashable] {
        items.map { AnyHashable($0.id) }
    }
    
    private var selectedID: AnyHashable? {
        items.first(where: isSelected).map { AnyHashable($0.id) }
    }
}
