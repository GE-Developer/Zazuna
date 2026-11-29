//
//  CalendarColumn.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI
import WidgetKit

struct CalendarColumn: View {
    let day: CalendarDay
    let weekday: String
    
    var body: some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background { fill }
            .accessibilityElement(children: .combine)
    }
}

// MARK: - Builder
extension CalendarColumn {
    private var content: some View {
        VStack(spacing: 3) {
            Text(weekday)
                .font(.caption2.weight(.medium))
                .foregroundStyle(Color.zazuna.secondaryText)
                .fitsOneLine()
            CalendarNumber(day: day, size: 25, font: .subheadline)
            mark
                .frame(height: 24)
        }
    }
    
    @ViewBuilder
    private var mark: some View {
        if let due = day.dues.first {
            DueMark(due: due, moreCount: day.dues.count - 1, size: 19)
        } else {
            Circle()
                .fill(Color.zazuna.timeline)
                .frame(width: 4, height: 4)
        }
    }
    
    @ViewBuilder
    private var fill: some View {
        if let due = day.dues.first {
            Color.zazuna.customGlyph(due.colorHex)
                .opacity(0.16)
                .clipShape(.rect(cornerRadius: 11, style: .continuous))
        }
    }
}
