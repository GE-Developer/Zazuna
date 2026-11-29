//
//  AddCircleMenu.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct AddCircleMenu<Items: View>: View {
    let title: String
    
    @ViewBuilder let items: Items
    
    var body: some View {
        content
    }
}

// MARK: - Builder
extension AddCircleMenu {
    private var content: some View {
        Menu {
            items
        } label: {
            AddCircleLabel()
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .pointerHighlight(.circle)
        .accessibilityLabel(title)
    }
}
