//
//  OptionPicker.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct OptionPicker<Value: Hashable>: View {
    let title: String
    let values: [Value]
    
    @Binding var selection: Value
    
    let label: @MainActor (Value) -> String
    
    var body: some View {
        Picker(title, selection: $selection) {
            ForEach(values, id: \.self) { value in
                Text(label(value)).tag(value)
            }
        }
    }
}
