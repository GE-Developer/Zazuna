//
//  CardPeriodMenu.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct CardPeriodMenu: View {
    let item: CardPeriodItem
    let isLocked: Bool
    let select: (AssistantOp) -> Void
    
    private let hitInset: CGFloat = 12
    
    var body: some View {
        content
            .font(.subheadline)
    }
}

// MARK: - Builder
extension CardPeriodMenu {
    @ViewBuilder
    private var content: some View {
        if item.presets.isEmpty {
            title
        } else {
            menu
        }
    }
    
    private var title: some View {
        Text(item.title)
            .foregroundStyle(Color.zazuna.mainText)
            .multilineTextAlignment(.leading)
    }
    
    private var menu: some View {
        Menu {
            ForEach(item.presets) { preset in
                Toggle(preset.title, isOn: Binding(get: { preset.isSelected }, set: { _ in select(preset.op) }))
            }
        } label: {
            HStack(alignment: .firstTextBaseline, spacing: Metrics.labelGap) {
                title
                ExpandMark()
                    .animation(.feedback) { $0.opacity(isLocked ? 0 : 1) }
            }
            .tapArea(height: hitInset)
        }
        .buttonStyle(.pressableText)
        .pointerHighlight(.capsule)
        .allowsHitTesting(!isLocked)
        .accessibilityLabel(item.title)
        .accessibilityHint(isLocked ? "" : item.hint)
        .accessibilityRemoveTraits(isLocked ? .isButton : [])
    }
}
