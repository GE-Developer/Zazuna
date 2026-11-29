//
//  WidgetBackground.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI
import WidgetKit

struct WidgetBackground: View {
    @Environment(\.colorSchemeContrast) private var contrast
    
    let glow: [Color]
    let date: Date
    
    var body: some View {
        content
    }
}

// MARK: - Builder
extension WidgetBackground {
    private var content: some View {
        Color.zazuna.background
            .overlay {
                if contrast == .standard {
                    PolyMeshView(colors: glow, field: .widget, time: date.timeIntervalSinceReferenceDate)
                }
            }
    }
}
