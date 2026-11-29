//
//  FormValueRow.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct FormValueRow: View {
    let title: String
    let value: String
    
    var body: some View {
        content
            .rowHeight(.field)
            .contentShape(.rect)
    }
}

// MARK: - Builder
extension FormValueRow {
    private var content: some View {
        AdaptiveStack {
            Text(title)
                .foregroundStyle(Color.zazuna.mainText)
        } trailing: {
            HStack(spacing: 6) {
                Text(value)
                    .foregroundStyle(Color.zazuna.secondaryText)
                Image.system.selector
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.zazuna.secondaryText)
                    .accessibilityHidden(true)
            }
        }
    }
}
