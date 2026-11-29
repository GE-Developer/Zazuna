//
//  SpendsSummary.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI
import WidgetKit

struct SpendsSummary: View {
    let vm: SpendsWidgetViewModel
    let amountFont: Font
    
    var body: some View {
        content
            .foregroundStyle(Color.zazuna.mainText)
            .accessibilityElement(children: .combine)
    }
}

// MARK: - Builder
extension SpendsSummary {
    private var content: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(vm.title)
                .font(.caption.weight(.medium))
                .lineLimit(2)
            MoneyLabel(money: vm.amount)
                .font(amountFont)
                .fontDesign(.rounded)
                .privacySensitive()
                .widgetAccentable()
            FittingText(text: vm.totalText, shortText: vm.totalShortText, money: vm.totalMoney)
                .font(.footnote.weight(.semibold))
                .privacySensitive()
        }
    }
}
