//
//  LedgerTile.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct LedgerTile: View {
    @Environment(\.colorSchemeContrast) private var contrast
    
    let title: String
    let amount: MoneyStrings
    let value: String
    let hint: String
    let isIncome: Bool
    let isSelected: Bool
    let isDimmed: Bool
    let action: () -> Void
    
    private let radius = Metrics.controlRadius
    
    var body: some View {
        Button(action: action) {
            content
        }
        .buttonStyle(.pressable)
        .pointerHighlight(shape)
        .opacity(isDimmed ? dimming : 1)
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
        VStack(alignment: .leading, spacing: Metrics.spaceXXS) {
            Text(title)
                .font(.subheadline)
                .foregroundStyle(Color.zazuna.secondaryText)
                .fitsOneLine()
            MoneyLabel(money: amount)
                .font(.headline.monospacedDigit())
                .foregroundStyle(isIncome ? Color.zazuna.income : Color.zazuna.mainText)
        }
        .frame(maxWidth: .infinity, minHeight: Metrics.minRowHeight, alignment: .leading)
        .padding(.horizontal, Metrics.cardInset)
        .padding(.vertical, Metrics.spaceXS)
        .background(Color.zazuna.groupBackground, in: shape)
        .overlay {
            shape.strokeBorder(isSelected ? Color.zazuna.accent : Color.zazuna.clear, lineWidth: Metrics.selectionBorder)
        }
        .contentShape(shape)
    }
}

// MARK: - Logic
extension LedgerTile {
    private var dimming: Double {
        contrast == .increased ? Metrics.contrastDimming : Metrics.labelDimming
    }
    
    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: radius, style: .continuous)
    }
}
