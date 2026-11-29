//
//  LedgerRow.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct LedgerRow: View {
    let item: LedgerItem
    
    var body: some View {
        content
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(item.accessibilityLabel)
    }
}

// MARK: - Builder
extension LedgerRow {
    private var content: some View {
        ListRow(height: .avatar, valueShare: Metrics.moneyShare) {
            TintedIcon(image: Image.system.entry(item.entry.category), color: item.color)
        } title: {
            RowTitles(title: item.title, subtitle: item.subtitle)
        } value: {
            RowValue(
                money: item.amount,
                subtitle: item.convertedText,
                moneyColor: item.isIncome ? Color.zazuna.income : Color.zazuna.mainText
            )
        }
    }
}
