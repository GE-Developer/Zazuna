//
//  FlowRow.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct FlowRow: View {
    let item: FlowRowItem
    
    var body: some View {
        content
            .rowPadding()
            .contentShape(.rect)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(item.accessibilityLabel)
            .accessibilityAddTraits(item.isSelected ? [.isButton, .isSelected] : .isButton)
    }
}

// MARK: - Builder
extension FlowRow {
    private var content: some View {
        ListRow(height: .avatar, valueShare: Metrics.moneyShare) {
            TintedIcon(image: Image.system.category(item.category), color: item.color)
        } title: {
            RowTitles(title: item.title, subtitle: item.subtitle)
        } value: {
            RowValue(money: item.amount, subtitle: item.percent, moneyColor: item.isIncome ? Color.zazuna.income : Color.zazuna.mainText)
        }
    }
}
