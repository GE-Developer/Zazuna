//
//  PaymentRow.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct PaymentRow: View {
    let item: PaymentItem
    var subtitle: String?
    
    var body: some View {
        content
            .accessibilityElement(children: .combine)
    }
}

// MARK: - Builder
extension PaymentRow {
    private var content: some View {
        ListRow(height: .avatar, valueShare: Metrics.moneyShare) {
            PaymentIconView(
                name: item.payment.name,
                colorHex: item.payment.colorHex,
                icon: item.payment.icon
            )
        } title: {
            Text(item.payment.name)
                .foregroundStyle(Color.zazuna.mainText)
                .lineLimit(2)
        } value: {
            RowValue(money: item.amount, subtitle: subtitle ?? item.dueText)
        }
    }
}
