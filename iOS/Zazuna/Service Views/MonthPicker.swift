//
//  MonthPicker.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct MonthPicker: View {
    let title: String
    let months: [Date]
    
    @Binding var selection: Date
    
    let label: (Date) -> String
    
    var body: some View {
        Picker(title, selection: $selection) {
            ForEach(months, id: \.self) { month in
                Text(label(month)).tag(month)
            }
        }
        .pickerStyle(.inline)
        .labelsHidden()
    }
}
