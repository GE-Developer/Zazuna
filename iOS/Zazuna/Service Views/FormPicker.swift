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
            Picker(title, selection: $selection) {
                ForEach(values, id: \.self) { value in
                    Text(label(value)).tag(value)
                }
            }
            .pickerStyle(.inline)
        } label: {
            FormValueRow(title: title, value: label(selection))
        }
    }
}
