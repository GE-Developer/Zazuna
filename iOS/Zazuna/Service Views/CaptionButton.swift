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
    let action: @MainActor () -> Void
    
    var body: some View {
        Button(action: action) {
            CostCaption(title: title, isExpandable: true)
        }
        .buttonStyle(.pressableText)
        .pointerHighlight(.capsule)
        .accessibilityHint(hint)
    }
}
