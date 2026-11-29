//
//  AddCircleButton.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct AddCircleButton: View {
    let title: String
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            AddCircleLabel()
        }
        .buttonStyle(.plain)
        .pointerHighlight(.circle)
        .accessibilityLabel(title)
    }
}
