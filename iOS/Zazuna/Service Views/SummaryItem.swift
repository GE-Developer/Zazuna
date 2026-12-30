//
//  SummaryItem.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct SummaryItem: View {
    @Environment(\.isStacked) private var isStacked
    
    var title = ""
    var money: MoneyStrings?
    let subtitle: String
    var alignment = HorizontalAlignment.leading
    
    var body: some View {
        content
            .accessibilityElement(children: .combine)
    }
}

// MARK: - Builder
extension SummaryItem {
    private var content: some View {
        VStack(alignment: isStacked ? .leading : alignment, spacing: Metrics.spaceXXS) {
            value
                .font(.headline)
                .foregroundStyle(Color.zazuna.mainText)
            Text(subtitle)
                .font(.subheadline)
                .foregroundStyle(Color.zazuna.secondaryText)
        }
    }
    
    @ViewBuilder
    private var value: some View {
        if let money {
            MoneyLabel(money: money)
        } else {
            Text(title)
                .fixedSize(horizontal: !isStacked, vertical: false)
        }
    }
}
