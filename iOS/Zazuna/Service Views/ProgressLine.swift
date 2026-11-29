//
//  ProgressLine.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI
import WidgetKit

struct ProgressLine: View {
    let fraction: Double
    
    var color = Color.zazuna.accent
    var height: CGFloat = 6
    
    var body: some View {
        content
            .frame(height: height)
            .accessibilityHidden(true)
    }
}

// MARK: - Builder
extension ProgressLine {
    private var content: some View {
        GeometryReader { geometry in
            Capsule()
                .fill(Color.zazuna.timeline)
                .overlay(alignment: .leading) {
                    Capsule()
                        .fill(color)
                        .frame(width: max(height, geometry.size.width * min(max(fraction, 0), 1)))
                        .opacity(fraction > 0 ? 1 : 0)
                        .widgetAccentable()
                }
        }
    }
}
