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
    var subtitleLines: Int? = 2
    
    var body: some View {
        content
    }
}

// MARK: - Builder
extension RowValue {
    private var content: some View {
        VStack(alignment: .trailing, spacing: 2) {
            MoneyLabel(money: money)
                .fontDesign(.monospaced)
                .foregroundStyle(moneyColor)
            
            if let subtitle {
                Text(subtitle)
                    .font(subtitleFont)
                    .foregroundStyle(Color.zazuna.secondaryText)
                    .lineLimit(subtitleLines)
                    .multilineTextAlignment(.trailing)
            }
        }
    }
}
