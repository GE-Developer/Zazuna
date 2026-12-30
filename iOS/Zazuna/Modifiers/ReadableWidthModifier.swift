//
//  ReadableWidthModifier.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct ReadableWidthModifier: ViewModifier {
    @State private var screenWidth: CGFloat = 0
    
    let width: CGFloat
    
    func body(content: Content) -> some View {
        content
            .contentMargins(.horizontal, margin, for: .scrollContent)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { screenWidth = $0 }
    }
}

// MARK: - Logic
extension ReadableWidthModifier {
    private var margin: CGFloat? {
        let margin = (screenWidth - width) / 2
        return margin > Metrics.listMargin ? margin : nil
    }
}
