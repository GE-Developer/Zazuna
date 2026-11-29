//
//  View + Widget.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI
import WidgetKit

extension View {
    func widgetLight(_ glow: [Color], at date: Date) -> some View {
        containerBackground(for: .widget) {
            WidgetBackground(glow: glow, date: date)
        }
    }
    
    func widgetCard(padding: CGFloat, cornerRadius: CGFloat = 16, fills: Bool = true) -> some View {
        modifier(WidgetCardModifier(padding: padding, cornerRadius: cornerRadius, fills: fills))
    }
    
    func fullColorOnly() -> some View {
        modifier(FullColorModifier())
    }
}
