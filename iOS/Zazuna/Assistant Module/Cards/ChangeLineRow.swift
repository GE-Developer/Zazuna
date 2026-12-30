//
//  ChangeLineRow.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct ChangeLineRow: View {
    let item: ChangeLineItem
    
    var body: some View {
        content
    }
}

// MARK: - Builder
extension ChangeLineRow {
    private var content: some View {
        AdaptiveStack(alignment: .firstTextBaseline) {
            Text(item.title)
                .foregroundStyle(Color.zazuna.secondaryText)
        } trailing: {
            ChangeValueView(before: item.before, after: item.after)
        }
        .font(.subheadline)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(item.spokenText)
    }
}
