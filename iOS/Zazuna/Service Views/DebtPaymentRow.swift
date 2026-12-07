//
//  DebtPaymentRow.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct DebtPaymentRow: View {
    let item: DebtPaymentItem
    let color: ShareColor
    
    var body: some View {
        content
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(item.accessibilityLabel)
    }
}

// MARK: - Builder
extension DebtPaymentRow {
    private var content: some View {
        ListRow(height: .avatar, valueShare: Metrics.moneyShare) {
            TintedIcon(image: Image.system.repayment, color: color)
        } title: {
            RowTitles(title: item.title, subtitle: item.subtitle)
        } value: {
            RowValue(money: item.amount, subtitle: nil)
        }
    }
}
