//
//  DayBadge.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct DayBadge: View {
    let item: DueItem
    
    var body: some View {
        content
            .frame(minWidth: 42, minHeight: 42)
            .widgetCard(padding: 3, cornerRadius: 12, fills: false)
            .accessibilityHidden(true)
    }
}

// MARK: - Builder
extension DayBadge {
    private var content: some View {
        VStack(spacing: -2) {
            Text(item.monthName)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(Color.zazuna.secondaryText)
            Text(item.dayNumber)
                .font(.title3.bold())
                .fontDesign(.rounded)
                .foregroundStyle(Color.zazuna.mainText)
        }
        .fitsOneLine(scale: Metrics.glyphScale)
        .fixedSize()
    }
}
