//
//  BalanceHeader.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct BalanceHeader: View {
    let title: String
    let item: BalanceHeaderItem?
    let action: () -> Void
    
    var body: some View {
        content
    }
}

// MARK: - Builder
extension BalanceHeader {
    private var content: some View {
        Section {
            button
                .clearRow(top: Metrics.heroTop)
        }
    }
    
    private var button: some View {
        Button(action: action) {
            label
        }
        .buttonStyle(.pressableText)
        .pointerHighlight(.rect(cornerRadius: Metrics.cardRadius))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(item?.amount.spokenText ?? "")
        .accessibilityAddTraits(.isButton)
    }
    
    private var label: some View {
        VStack(spacing: Metrics.labelGap) {
            eyebrow
            HeaderAmount(money: item?.amount ?? .noValue, color: item?.hasValue == true ? Color.zazuna.mainText : Color.zazuna.secondaryText)
                .animation(.feedback) { $0.opacity(item == nil ? 0 : 1) }
        }
        .frame(maxWidth: .infinity)
        .contentShape(.rect)
    }
    
    private var eyebrow: some View {
        HStack(spacing: Metrics.labelGap) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.zazuna.mainText)
                .fitsOneLine()
            
            ExpandMark()
        }
    }
}
