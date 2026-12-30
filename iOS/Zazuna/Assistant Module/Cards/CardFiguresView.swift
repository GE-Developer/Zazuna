//
//  CardFiguresView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct CardFiguresView: View {
    let items: [CardFigureItem]
    
    var body: some View {
        content
            .font(.subheadline)
    }
}

// MARK: - Builder
extension CardFiguresView {
    private var content: some View {
        VStack(spacing: Metrics.spaceS) {
            ForEach(items) { row($0) }
        }
    }
    
    private func row(_ item: CardFigureItem) -> some View {
        AdaptiveStack(alignment: .firstTextBaseline) {
            Text(item.title)
                .foregroundStyle(Color.zazuna.secondaryText)
        } trailing: {
            if let amount = item.amount {
                MoneyLabel(money: amount)
                    .monospacedDigit()
                    .foregroundStyle(Color.zazuna.mainText)
            } else {
                Text(item.text)
                    .foregroundStyle(Color.zazuna.mainText)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
