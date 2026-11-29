//
//  CaptionButton.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct CaptionButton: View {
    let title: String
    let hint: String
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            CostCaption(title: title, isExpandable: true)
        }
        .buttonStyle(.plain)
        .pointerHighlight(.capsule)
        .accessibilityHint(hint)
    }
}
