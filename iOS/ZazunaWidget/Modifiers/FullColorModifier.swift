//
//  FullColorModifier.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI
import WidgetKit

struct FullColorModifier: ViewModifier {
    @Environment(\.widgetRenderingMode) private var renderingMode
    
    func body(content: Content) -> some View {
        if renderingMode == .fullColor {
            content
        }
    }
}
