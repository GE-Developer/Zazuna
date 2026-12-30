//
//  BalanceBlock.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct BalanceBlock: View {
    let title: String
    let amount: MoneyStrings
    var alignment: HorizontalAlignment = .leading
    
    var body: some View {
        content
            .accessibilityElement(children: .combine)
            .layoutPriority(1)
    }
}

// MARK: - Builder
extension BalanceBlock {
    private var content: some View {
        VStack(alignment: alignment, spacing: 0) {
            Text(title)
                .font(.caption2.weight(.medium))
                .foregroundStyle(Color.zazuna.secondaryText)
                .fitsOneLine()
            MoneyLabel(money: amount)
                .font(.footnote.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(Color.zazuna.mainText)
                .privacySensitive()
        }
    }
}
