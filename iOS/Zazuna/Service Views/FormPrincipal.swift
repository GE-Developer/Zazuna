//
//  FormPrincipal.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct FormPrincipal: ToolbarContent {
    let title: String
    let subtitle: String
    
    var body: some ToolbarContent {
        ToolbarItem(placement: .principal) {
            content
        }
    }
}

// MARK: - Builder
extension FormPrincipal {
    private var content: some View {
        VStack(spacing: 0) {
            Text(title)
                .font(.headline)
                .foregroundStyle(Color.zazuna.mainText)
            Text(subtitle)
                .font(.caption)
                .foregroundStyle(Color.zazuna.secondaryText)
        }
        .fitsOneLine()
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}
