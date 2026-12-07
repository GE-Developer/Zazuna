//
//  MoneyLabel.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct MoneyLabel: View {
    let money: MoneyStrings
    
    var body: some View {
        content
            .lineLimit(1)
            .accessibilityElement()
            .accessibilityLabel(money.spokenText)
    }
}

// MARK: - Builder
extension MoneyLabel {
    private var content: some View {
        ViewThatFits(in: .horizontal) {
            Text(money.full)
            Text(money.rounded)
            Text(money.compact)
                .minimumScaleFactor(Metrics.moneyScale)
        }
    }
}
