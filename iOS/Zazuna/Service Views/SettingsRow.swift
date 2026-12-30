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
    var isDestructive = false
    var value = ""
    var money: MoneyStrings?
    var valueTruncation: Text.TruncationMode?
    var isBusy = false
    
    var body: some View {
        content
            .opacity(isEnabled ? 1 : Metrics.disabledOpacity)
            .overlay(alignment: .trailing) {
                if isBusy {
                    ProgressView()
                }
            }
    }
}

// MARK: - Builder
extension SettingsRow {
    private var content: some View {
        ListRow(height: .line, valueShare: money == nil ? nil : Metrics.moneyShare) {
            image
                .imageScale(.large)
                .foregroundStyle(tint)
                .accessibilityHidden(true)
        } title: {
            Text(title)
                .foregroundStyle(tint)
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

// MARK: - Logic
extension SettingsRow {
    private var tint: Color {
        isDestructive ? Color.zazuna.destructive : Color.zazuna.mainText
    }
}
