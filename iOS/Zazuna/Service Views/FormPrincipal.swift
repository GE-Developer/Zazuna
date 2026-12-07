//
//  FormPrincipal.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct FormPrincipal: View {
    let title: String
    let subtitle: String
    
    var body: some View {
        content
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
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
    }
}
