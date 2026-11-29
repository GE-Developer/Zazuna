//
//  LedgerTile.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct LedgerTile: View {
    let title: String
    let amount: MoneyStrings
    let value: String
    let hint: String
    let isIncome: Bool
    let isSelected: Bool
    let isDimmed: Bool
    let action: () -> Void
    
    private let radius: CGFloat = 18
    
    var body: some View {
        Button(action: action) {
            content
        }
        .buttonStyle(.plain)
        .pointerHighlight(shape)
        .opacity(isDimmed ? 0.4 : 1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(value)
        .accessibilityHint(hint)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }
}

// MARK: - Builder
extension LedgerTile {
    private var content: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.subheadline)
                .foregroundStyle(Color.zazuna.secondaryText)
                .fitsOneLine()
            MoneyLabel(money: amount)
                .font(.headline.monospaced())
                .foregroundStyle(isIncome ? Color.zazuna.income : Color.zazuna.mainText)
        }
        .frame(maxWidth: .infinity, minHeight: Metrics.minRowHeight, alignment: .leading)
        .padding(.horizontal, Metrics.cardInset)
        .padding(.vertical, 6)
        .background(Color.zazuna.groupBackground, in: shape)
        .overlay {
            shape.strokeBorder(isSelected ? Color.zazuna.accent : Color.zazuna.clear, lineWidth: Metrics.selectionBorder)
        }
        .contentShape(shape)
    }
}

// MARK: - Logic
extension LedgerTile {
    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: radius, style: .continuous)
    }
}
