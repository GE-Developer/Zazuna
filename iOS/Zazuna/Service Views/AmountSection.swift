//
//  AmountSection.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct AmountSection: View {
    let title: String
    var isIncome = false
    var hint: String?
    
    @Binding var amount: AmountInput
    @Binding var currency: String
    
    @FocusState.Binding var focus: InputField?
    
    var body: some View {
        content
            .onChange(of: amount.text) { sanitize() }
            .onChange(of: currency) { sanitize() }
    }
}

// MARK: - Builder
extension AmountSection {
    private var content: some View {
        Section {
            AmountRow(
                title: title,
                placeholder: amount.placeholder,
                unit: amount.unit(for: currency),
                separator: amount.separator(for: currency),
                isIncome: isIncome,
                field: .saved,
                text: $amount.text,
                focus: $focus
            )
        } footer: {
            FormHint(text: hint)
        }
        .listRowBackground(Color.zazuna.groupBackground)
    }
}

// MARK: - Logic
extension AmountSection {
    private func sanitize() {
        amount.sanitize(for: currency)
    }
}
