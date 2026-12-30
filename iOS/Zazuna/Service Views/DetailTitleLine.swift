//
//  DetailTitleLine.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct DetailTitleLine<Subtitle: View>: View {
    let title: String
    let image: Image
    let color: ShareColor
    
    @ViewBuilder let subtitle: Subtitle
    
    var body: some View {
        content
            .clearRow(top: Metrics.heroTop)
    }
}

// MARK: - Builder
extension DetailTitleLine {
    private var content: some View {
        HStack(spacing: Metrics.iconSpacing) {
            TintedIcon(image: image, color: color, size: Metrics.titleIcon)
            
            VStack(alignment: .leading, spacing: Metrics.spaceXXS) {
                Text(title)
                    .font(.title2.bold())
                    .foregroundStyle(Color.zazuna.mainText)
                    .accessibilityAddTraits(.isHeader)
                
                subtitle
                    .font(.subheadline)
                    .foregroundStyle(Color.zazuna.secondaryText)
            }
            .multilineTextAlignment(.leading)
            
            Spacer(minLength: 0)
        }
    }
}
