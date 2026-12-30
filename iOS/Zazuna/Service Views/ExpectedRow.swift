//
//  ExpectedRow.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct ExpectedRow: View {
    let item: ExpectedItem
    var receive: (() -> Void)?
    
    private let markSize: CGFloat = 24
    
    var body: some View {
        content
    }
}

// MARK: - Builder
extension ExpectedRow {
    private var content: some View {
        ListRow(height: .avatar, valueShare: Metrics.moneyShare) {
            mark
                .accessibilityHidden(true)
        } title: {
            RowTitles(
                title: item.title,
                subtitle: item.subtitle,
                subtitleImage: Image.system.recurring,
                subtitleColor: item.isOverdue ? Color.zazuna.warning : Color.zazuna.secondaryText
            )
        } value: {
            RowValue(money: item.amount, subtitle: item.categoryTitle, moneyColor: Color.zazuna.secondaryText)
        }
    }
    
    @ViewBuilder
    private var mark: some View {
        if let receive {
            Button(action: receive) {
                circle
                    .tapArea(width: (Metrics.hitTarget - Metrics.iconSlot) / 2)
            }
            .buttonStyle(.borderless)
        } else {
            circle
        }
    }
    
    private var circle: some View {
        Circle()
            .strokeBorder(Color.zazuna.income, style: StrokeStyle(lineWidth: 2, dash: [3.5, 3]))
            .frame(width: markSize, height: markSize)
            .frame(width: Metrics.iconSlot, height: Metrics.hitTarget)
    }
}
