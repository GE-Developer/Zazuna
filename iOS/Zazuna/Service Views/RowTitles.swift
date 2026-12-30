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
    var titleColor = Color.zazuna.mainText
    var subtitleColor = Color.zazuna.secondaryText
    var subtitleFont = Font.caption
    var lines: Int? = 2
    
    var body: some View {
        content
            .lineLimit(lines)
            .multilineTextAlignment(.leading)
    }
}

// MARK: - Builder
extension RowTitles {
    private var content: some View {
        VStack(alignment: .leading, spacing: Metrics.spaceXXS) {
            Text(title)
                .foregroundStyle(titleColor)
            
            if let subtitle {
                subtitleLine(subtitle)
                    .font(subtitleFont)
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
