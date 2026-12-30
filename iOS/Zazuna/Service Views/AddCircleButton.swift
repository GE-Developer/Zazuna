//
//  AddCircleButton.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct AddCircleButton: View {
    let title: String
    let action: @MainActor () -> Void
    
    var body: some View {
        Button(action: action) {
            AddCircleLabel()
        }
        .buttonStyle(.pressable)
        .pointerHighlight(.circle)
        .accessibilityLabel(title)
    }
}
