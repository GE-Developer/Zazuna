//
//  RowValue.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct RowValue: View {
    let money: MoneyStrings
    let subtitle: String?
    var subtitleFont = Font.caption
    var moneyColor = Color.zazuna.mainText
    var subtitleColor = Color.zazuna.secondaryText
    var subtitleLines: Int? = 2
    
    var body: some View {
        content
    }
}

// MARK: - Builder
extension RowValue {
    private var content: some View {
        VStack(alignment: .trailing, spacing: Metrics.spaceXXS) {
            MoneyLabel(money: money)
                .monospacedDigit()
                .foregroundStyle(moneyColor)
            
            if let subtitle {
                Text(subtitle)
                    .font(subtitleFont)
                    .foregroundStyle(subtitleColor)
                    .lineLimit(subtitleLines)
                    .multilineTextAlignment(.trailing)
            }
        }
    }
}
