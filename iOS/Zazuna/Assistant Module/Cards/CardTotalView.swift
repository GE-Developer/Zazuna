//
//  CardTotalView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct CardTotalView: View {
    let title: String
    var amount: MoneyStrings?
    var notes: [String] = []
    var period: CardPeriodItem?
    var isLocked = false
    var select: (AssistantOp) -> Void = { _ in }
    
    var body: some View {
        content
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Builder
extension CardTotalView {
    private var content: some View {
        VStack(alignment: .leading, spacing: Metrics.spaceXXS) {
            if let period {
                AdaptiveStack(alignment: .firstTextBaseline) {
                    heading
                } trailing: {
                    CardPeriodMenu(item: period, isLocked: isLocked, select: select)
                }
            } else {
                heading
            }
            
            details
                .accessibilityHidden(true)
        }
    }
    
    private var heading: some View {
        Text(title)
            .font(.subheadline)
            .foregroundStyle(Color.zazuna.secondaryText)
            .accessibilityLabel(([title, amount?.spokenText].compactMap(\.self) + notes).joined(separator: ", "))
            .accessibilityAddTraits(.isHeader)
    }
    
    @ViewBuilder
    private var details: some View {
        if let amount {
            MoneyLabel(money: amount)
                .font(.title2.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(Color.zazuna.mainText)
                .textSelection(.enabled)
        }
        
        ForEach(Array(notes.enumerated()), id: \.offset) { _, note in
            Text(note)
                .font(.subheadline)
                .foregroundStyle(Color.zazuna.secondaryText)
                .textSelection(.enabled)
        }
    }
}
