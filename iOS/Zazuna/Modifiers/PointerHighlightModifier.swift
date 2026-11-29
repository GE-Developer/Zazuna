//
//  PointerHighlightModifier.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct PointerHighlightModifier<Highlight: Shape>: ViewModifier {
    let shape: Highlight
    
    func body(content: Content) -> some View {
        content
            .contentShape(.hoverEffect, shape)
            .hoverEffect()
    }
}
