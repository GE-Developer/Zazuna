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
    
    let label: (Date) -> String
    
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
            MonthPicker(title: title, months: months, selection: $selection, label: label)
        } label: {
            HStack(spacing: 4) {
                Text(label(selection))
                Image.system.expand
                    .font(.footnote.weight(.semibold))
            }
        }
    }
}
