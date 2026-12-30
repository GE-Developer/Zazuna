//
//  TotalSectionHeader.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct TotalSectionHeader: View {
    let title: String
    let total: MoneyStrings
    
    var body: some View {
        content
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
    }
}

// MARK: - Builder
extension TotalSectionHeader {
    private var content: some View {
        HStack(spacing: Metrics.spaceS) {
            SectionTitle(title: title, isSecondary: true)
            Spacer(minLength: 0)
            MoneyLabel(money: total)
                .font(.subheadline.monospacedDigit())
                .foregroundStyle(Color.zazuna.secondaryText)
        }
    }
}
