//
//  WidgetCardModifier.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI
import WidgetKit

struct WidgetCardModifier: ViewModifier {
    @Environment(\.widgetRenderingMode) private var renderingMode
    
    let padding: CGFloat
    let cornerRadius: CGFloat
    let fills: Bool
    
    func body(content: Content) -> some View {
        content
            .padding(padding)
            .frame(maxWidth: limit, maxHeight: limit)
            .background { card }
    }
    
    private var limit: CGFloat? {
        fills ? .infinity : nil
    }
    
    private var card: some View {
        Color.zazuna.groupBackground
            .opacity(renderingMode == .fullColor ? 1 : 0.1)
            .clipShape(.rect(cornerRadius: cornerRadius, style: .continuous))
    }
}
