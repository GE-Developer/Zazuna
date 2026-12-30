//
//  OpenAIMoneyRow.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct OpenAIMoneyRow: View {
    let title: String
    let item: OpenAIMoneyItem
    let isSaving: Bool
    
    var body: some View {
        content
    }
}

// MARK: - Builder
extension OpenAIMoneyRow {
    private var content: some View {
        ListRow(height: .lines, valueShare: Metrics.moneyShare) {
            EmptyView()
        } title: {
            RowTitles(
                title: title,
                subtitle: item.subtitle,
                subtitleColor: item.isInvitation ? Color.zazuna.accent : Color.zazuna.secondaryText,
                lines: nil
            )
        } value: {
            if isSaving {
                ProgressView()
            } else if let value = item.value {
                RowValue(money: value, subtitle: nil, moneyColor: item.isLow ? Color.zazuna.warning : Color.zazuna.mainText)
            }
        }
    }
}
