//
//  ChoiceChips.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct ChoiceChips<Item: Identifiable, Trailing: View>: View {
    let items: [Item]
    var edge = ChipEdge.card
    var fill = Color.zazuna.background
    let title: @MainActor (Item) -> String
    let image: @MainActor (Item) -> Image?
    let isSelected: @MainActor (Item) -> Bool
    let select: @MainActor (Item) -> Void
    
    @ViewBuilder let trailing: Trailing
    
    var body: some View {
        ChipScroller(edge: edge, items: itemIDs, selected: selectedID) {
            ForEach(items) { chip($0) }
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
            .background(isSelected(item) ? Color.zazuna.accent : fill, in: .capsule)
        }
        .buttonStyle(.pressable)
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
        items.first { isSelected($0) }.map { AnyHashable($0.id) }
    }
}
