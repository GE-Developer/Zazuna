//
//  SpendRow.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct SpendRow: View {
    let item: SpendItem
    
    var body: some View {
        content
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(item.accessibilityLabel)
    }
}

// MARK: - Builder
extension SpendRow {
    private var content: some View {
        ListRow(height: .avatar, valueShare: Metrics.moneyShare) {
            TintedIcon(image: Image.system.category(item.category), color: item.color)
        } title: {
            RowTitles(title: item.title, subtitle: item.subtitle, subtitleImage: subtitleImage)
        } value: {
            RowValue(money: item.amount, subtitle: item.valueSubtitle, moneyColor: moneyColor, subtitleLines: item.setAsideText == nil ? 2 : nil)
        }
    }
}

// MARK: - Logic
extension SpendRow {
    private var subtitleImage: Image? {
        item.isRecurring ? Image.system.recurring : nil
    }
    
    private var moneyColor: Color {
        item.isIncome ? Color.zazuna.income : Color.zazuna.mainText
    }
}
