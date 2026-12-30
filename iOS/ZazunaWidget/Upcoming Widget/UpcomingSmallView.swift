//
//  UpcomingSmallView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI
import WidgetKit

struct UpcomingSmallView: View {
    @Environment(\.widgetContentMargins) private var margins
    
    let item: DueItem
    
    var body: some View {
        content
            .padding(margins)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            .widgetURL(item.url)
    }
}

// MARK: - Builder
extension UpcomingSmallView {
    private var content: some View {
        VStack(alignment: .leading, spacing: 0) {
            top
            Spacer(minLength: Metrics.spaceXS)
            bottom
        }
    }
    
    private var top: some View {
        HStack(alignment: .top) {
            PaymentIconView(
                name: item.due.name,
                colorHex: item.due.colorHex,
                icon: item.due.icon,
                size: 42
            )
            .widgetAccentable()
            Spacer()
            DayBadge(item: item)
        }
    }
    
    private var bottom: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(item.due.name)
                .font(.subheadline.weight(.medium))
                .fitsOneLine()
            MoneyLabel(money: item.amount)
                .font(.title.bold())
                .fontDesign(.rounded)
                .privacySensitive()
            dueLine
        }
        .foregroundStyle(Color.zazuna.mainText)
    }
    
    private var dueLine: some View {
        HStack(spacing: 6) {
            FittingText(text: item.dueText, shortText: item.dueShortText)
            MoreBadge(count: item.moreCount)
        }
        .font(.footnote.weight(.semibold))
    }
}
