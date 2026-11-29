//
//  UpcomingCircularView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI
import WidgetKit

struct UpcomingCircularView: View {
    let item: DueItem
    
    var body: some View {
        content
            .accessibilityElement(children: .combine)
            .accessibilityLabel(item.due.name)
            .accessibilityValue(item.dueText)
            .widgetURL(item.url)
    }
}

// MARK: - Builder
extension UpcomingCircularView {
    private var content: some View {
        ZStack {
            AccessoryWidgetBackground()
            
            VStack(spacing: 1) {
                PaymentIconView(
                    name: item.due.name,
                    colorHex: nil,
                    icon: item.due.icon,
                    size: 24
                )
                .widgetAccentable()
                Text(item.shortDate)
                    .font(.caption2.weight(.semibold))
                    .fitsOneLine(scale: Metrics.glyphScale)
            }
            .padding(6)
        }
    }
}
