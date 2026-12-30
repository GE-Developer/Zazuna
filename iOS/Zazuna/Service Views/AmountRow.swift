//
//  AmountRow.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI
import UIKit

struct AmountRow: View {
    @Environment(\.keypadFocus) private var isKeypadActive
    
    let title: String
    let placeholder: String
    let unit: String
    let separator: String?
    var isIncome = false
    var field = InputField.amount
    
    @Binding var text: String
    
    @FocusState.Binding var focus: InputField?
    
    private let sign = "+"
    
    var body: some View {
        content
            .rowHeight(.message)
    }
}

// MARK: - Builder
extension AmountRow {
    private var content: some View {
        FormField(title: title) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                if isIncome {
                    Text(sign)
                        .accessibilityHidden(true)
                }
                
                input
                
                Text(unit)
                    .foregroundStyle(Color.zazuna.secondaryText)
                    .accessibilityHidden(true)
            }
            .font(.title3.weight(.semibold).monospacedDigit())
            .foregroundStyle(isIncome ? Color.zazuna.income : Color.zazuna.mainText)
            .lineLimit(1)
        }
    }
    
    @ViewBuilder
    private var input: some View {
        if isPad {
            AmountKeypadField(
                title: title,
                placeholder: placeholder,
                separator: separator,
                textColor: isIncome ? Color.zazuna.income : nil,
                isActive: isKeypadActive,
                text: $text
            )
            .frame(maxWidth: .infinity)
        } else {
            TextField(placeholder, text: $text)
                .keyboardType(.decimalPad)
                .focused($focus, equals: field)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityLabel(title)
        }
    }
}

// MARK: - Logic
extension AmountRow {
    private var isPad: Bool {
        UIDevice.current.userInterfaceIdiom == .pad
    }
}
