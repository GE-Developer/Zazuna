//
//  CardButton.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct CardButton: View {
    let item: CardButtonItem
    let action: (CardTap) -> Void
    
    var body: some View {
        Button(role: item.isDestructive ? .destructive : nil, action: { action(item.tap) }) {
            CardButtonLabel(title: item.title, color: color, isProminent: item.isProminent)
        }
        .buttonStyle(item.isProminent ? PressableButtonStyle.pressableWide : .pressable)
        .pointerHighlight(.rect(cornerRadius: item.isProminent ? Metrics.controlRadius : Metrics.hitTarget / 2))
        .accessibilityLabel(item.label)
        .disabled(!item.isEnabled)
    }
}

// MARK: - Logic
extension CardButton {
    private var color: Color {
        item.isDestructive ? Color.zazuna.destructive : Color.zazuna.accentStrong
    }
}
