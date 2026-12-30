//
//  FormPicker.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct FormPicker<Value: Hashable>: View {
    let title: String
    let values: [Value]
    
    @Binding var selection: Value
    
    let label: (Value) -> String
    
    var body: some View {
        content
            .accessibilityLabel(title)
            .accessibilityValue(label(selection))
    }
}

// MARK: - Builder
extension FormPicker {
    private var content: some View {
        Menu {
            OptionPicker(title: title, values: values, selection: $selection, label: { label($0) })
                .pickerStyle(.inline)
        } label: {
            FormValueRow(title: title, value: label(selection))
        }
    }
}
