//
//  MonthMenu.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct MonthMenu: View {
    let title: String
    let months: [Date]
    
    @Binding var selection: Date
    
    let label: @MainActor (Date) -> String
    
    var body: some View {
        content
            .accessibilityLabel(title)
            .accessibilityValue(label(selection))
    }
}

// MARK: - Builder
extension MonthMenu {
    private var content: some View {
        Menu {
            OptionPicker(title: title, values: months, selection: $selection, label: label)
                .pickerStyle(.inline)
                .labelsHidden()
        } label: {
            HStack(spacing: Metrics.spaceXS) {
                Text(label(selection))
                Image.system.expand
                    .font(.footnote.weight(.semibold))
            }
        }
    }
}
