//
//  ExternalRow.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct ExternalRow: View {
    let title: String
    let image: Image
    var value = ""
    var valueTruncation: Text.TruncationMode?
    let url: URL?
    
    var body: some View {
        content
    }
}

// MARK: - Builder
extension ExternalRow {
    @ViewBuilder
    private var content: some View {
        if let url {
            Link(destination: url) { label }
        }
    }
    
    private var label: some View {
        HStack(spacing: 8) {
            SettingsRow(title: title, image: image, value: value, valueTruncation: valueTruncation)
            Image.system.external
                .foregroundStyle(Color.zazuna.secondaryText)
        }
    }
}
