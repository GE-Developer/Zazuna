//
//  RowTitles.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct RowTitles: View {
    let title: String
    let subtitle: String?
    var subtitleImage: Image?
    var subtitleColor = Color.zazuna.secondaryText
    
    var body: some View {
        content
            .lineLimit(2)
            .multilineTextAlignment(.leading)
    }
}

// MARK: - Builder
extension RowTitles {
    private var content: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .foregroundStyle(Color.zazuna.mainText)
            
            if let subtitle {
                subtitleLine(subtitle)
                    .font(.caption)
                    .foregroundStyle(subtitleColor)
            }
        }
    }
    
    private func subtitleLine(_ subtitle: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 3) {
            if let subtitleImage {
                subtitleImage
                    .imageScale(.small)
                    .accessibilityHidden(true)
            }
            
            Text(subtitle)
        }
    }
}
