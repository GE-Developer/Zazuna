//
//  ProgressRing.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI
import WidgetKit

struct ProgressRing: View {
    let fraction: Double
    let text: String
    
    private let size: CGFloat = 58
    private let style = StrokeStyle(lineWidth: 7, lineCap: .round)
    
    var body: some View {
        content
            .padding(style.lineWidth / 2)
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

// MARK: - Builder
extension ProgressRing {
    private var content: some View {
        ZStack {
            Circle()
                .stroke(Color.zazuna.timeline, style: style)
            Circle()
                .trim(from: 0, to: fraction)
                .stroke(Color.zazuna.accent, style: style)
                .rotationEffect(.degrees(-90))
                .opacity(fraction > 0 ? 1 : 0)
                .widgetAccentable()
            Text(text)
                .font(.footnote.bold())
                .fontDesign(.rounded)
                .foregroundStyle(Color.zazuna.mainText)
                .fitsOneLine(scale: Metrics.glyphScale)
                .padding(Metrics.spaceS)
        }
    }
}
