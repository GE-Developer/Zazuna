//
//  ReadableWidthModifier.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct ReadableWidthModifier: ViewModifier {
    @State private var width: CGFloat = 0
    
    func body(content: Content) -> some View {
        content
            .contentMargins(.horizontal, margin, for: .scrollContent)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
    }
    
    private var margin: CGFloat? {
        let margin = (width - Metrics.readableWidth) / 2
        return margin > Metrics.listMargin ? margin : nil
    }
}
