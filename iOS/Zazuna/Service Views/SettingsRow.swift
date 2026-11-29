//
//  SettingsRow.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct SettingsRow: View {
    @Environment(\.isEnabled) private var isEnabled
    
    let title: String
    let image: Image
    var value = ""
    var money: MoneyStrings?
    var valueTruncation: Text.TruncationMode?
    
    var body: some View {
        content
            .opacity(isEnabled ? 1 : 0.4)
    }
}

// MARK: - Builder
extension SettingsRow {
    private var content: some View {
        ListRow(height: .line, valueShare: money == nil ? nil : Metrics.moneyShare) {
            image
                .imageScale(.large)
                .foregroundStyle(Color.zazuna.mainText)
                .accessibilityHidden(true)
        } title: {
            Text(title)
                .foregroundStyle(Color.zazuna.mainText)
                .multilineTextAlignment(.leading)
                .layoutPriority(1)
        } value: {
            details
        }
    }
    
    @ViewBuilder
    private var details: some View {
        if let money {
            MoneyLabel(money: money)
                .foregroundStyle(Color.zazuna.secondaryText)
        } else if let valueTruncation {
            Text(value)
                .foregroundStyle(Color.zazuna.secondaryText)
                .fitsOneLine()
                .truncationMode(valueTruncation)
        } else if !value.isEmpty {
            Text(value)
                .foregroundStyle(Color.zazuna.secondaryText)
        }
    }
}
