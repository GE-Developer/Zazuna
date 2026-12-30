//
//  DueRow.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI
import WidgetKit

struct DueRow: View {
    let item: DueItem
    
    var body: some View {
        content
            .padding(.horizontal, 6)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .accessibilityElement(children: .combine)
    }
}

// MARK: - Builder
extension DueRow {
    private var content: some View {
        HStack(spacing: Metrics.spaceS) {
            PaymentIconView(
                name: item.due.name,
                colorHex: item.due.colorHex,
                icon: item.due.icon,
                size: 26
            )
            .widgetAccentable()
            
            TitleValueLayout(valueShare: 0.5) {
                title
                MoneyLabel(money: item.amount)
                    .font(.footnote.weight(.semibold))
                    .fontDesign(.rounded)
                    .foregroundStyle(Color.zazuna.mainText)
                    .privacySensitive()
            }
        }
    }
    
    private var title: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(item.due.name)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Color.zazuna.mainText)
                .fitsOneLine()
            FittingText(text: item.dueText, shortText: item.dueShortText)
                .font(.caption2)
                .foregroundStyle(Color.zazuna.secondaryText)
        }
    }
}
