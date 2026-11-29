//
//  CalendarNumber.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI
import WidgetKit

struct CalendarNumber: View {
    @Environment(\.widgetRenderingMode) private var renderingMode
    
    let day: CalendarDay
    let size: CGFloat
    let font: Font
    
    var body: some View {
        content
            .font(font.weight(day.isToday ? .bold : .medium))
            .fontDesign(.rounded)
            .fitsOneLine(scale: Metrics.glyphScale)
            .frame(width: size, height: size)
    }
}

// MARK: - Builder
extension CalendarNumber {
    @ViewBuilder
    private var content: some View {
        if day.isToday {
            today
        } else {
            number
                .foregroundStyle(Color.zazuna.mainText)
        }
    }
    
    @ViewBuilder
    private var today: some View {
        if renderingMode == .fullColor {
            number
                .foregroundStyle(Color.zazuna.onAccent)
                .frame(width: size, height: size)
                .background(Color.zazuna.accent, in: .circle)
        } else {
            number
                .frame(width: size, height: size)
                .overlay { Circle().strokeBorder(lineWidth: 1.5) }
                .widgetAccentable()
        }
    }
    
    private var number: some View {
        Text(day.number, format: .number)
    }
}
