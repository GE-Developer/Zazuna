//
//  SegmentedPicker.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct SegmentedPicker<Value: Hashable>: View {
    let title: String
    let values: [Value]
    
    @Binding var selection: Value
    
    let label: (Value) -> String
    
    @State private var shown: Value?
    
    var body: some View {
        content
            .onChange(of: selection) { shown = nil }
    }
}

// MARK: - Builder
extension SegmentedPicker {
    private var content: some View {
        ViewThatFits(in: .horizontal) {
            picker
                .pickerStyle(.segmented)
            
            picker
                .pickerStyle(.menu)
                .tint(Color.zazuna.mainText)
                .padding(.horizontal, 6)
                .background(Color.zazuna.groupBackground, in: .capsule)
                .frame(maxWidth: .infinity)
        }
    }
    
    private var current: Binding<Value> {
        Binding {
            shown ?? selection
        } set: { value in
            shown = value
            Task { @MainActor in selection = value }
        }
    }
    
    private var picker: some View {
        Picker(title, selection: current) {
            ForEach(values, id: \.self) { value in
                Text(label(value)).tag(value)
            }
        }
    }
}
