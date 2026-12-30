//
//  PremiumRow.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct PremiumRow: View {
    let title: String
    let value: String
    
    var body: some View {
        content
            .accessibilityElement(children: .combine)
    }
}

// MARK: - Builder
extension PremiumRow {
    private var content: some View {
        ListRow(height: .line) {
            PremiumSymbol()
        } title: {
            Text(title)
                .fontWeight(.semibold)
                .multilineTextAlignment(.leading)
                .layoutPriority(1)
        } value: {
            Text(value)
        }
        .foregroundStyle(Color.zazuna.onAccent)
    }
}
