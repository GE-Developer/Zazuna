//
//  BalanceRow.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct BalanceRow: View {
    let item: BalanceRowItem
    
    var body: some View {
        content
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(item.accessibilityLabel)
    }
}

// MARK: - Builder
extension BalanceRow {
    private var content: some View {
        ListRow(height: .avatar, valueShare: Metrics.moneyShare) {
            TintedIcon(image: item.isStart ? Image.system.balanceStart : Image.system.balanceAdjustment, color: .payment(hex: nil))
        } title: {
            RowTitles(title: item.title, subtitle: item.subtitle)
        } value: {
            RowValue(money: item.amount, subtitle: item.difference)
        }
    }
}
