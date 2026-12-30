//
//  UpcomingRectangularView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI
import WidgetKit

struct UpcomingRectangularView: View {
    let item: DueItem
    
    var body: some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            .widgetURL(item.url)
    }
}

// MARK: - Builder
extension UpcomingRectangularView {
    private var content: some View {
        VStack(alignment: .leading, spacing: 1) {
            HStack(spacing: Metrics.spaceXS) {
                PaymentIconView(
                    name: item.due.name,
                    colorHex: nil,
                    icon: item.due.icon,
                    size: 16
                )
                Text(item.due.name)
                    .font(.headline)
                    .fitsOneLine()
            }
            .widgetAccentable()
            
            MoneyLabel(money: item.amount)
                .font(.body.weight(.semibold))
                .privacySensitive()
            
            HStack(spacing: 6) {
                FittingText(text: item.dueText, shortText: item.dueShortText)
                MoreBadge(count: item.moreCount)
            }
            .font(.footnote)
        }
    }
}
