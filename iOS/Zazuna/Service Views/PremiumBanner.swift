//
//  PremiumBanner.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct PremiumBanner: View {
    let title: String
    let message: String
    
    var body: some View {
        content
            .accessibilityElement(children: .combine)
    }
}

// MARK: - Builder
extension PremiumBanner {
    private var content: some View {
        HStack(spacing: Metrics.iconSpacing) {
            Image.system.premium
                .font(.title2.weight(.semibold))
                .frame(width: Metrics.iconSlot)
            
            VStack(alignment: .leading, spacing: Metrics.spaceXXS) {
                Text(title)
                    .font(.headline)
                Text(message)
                    .font(.subheadline)
            }
            .multilineTextAlignment(.leading)
            
            Spacer(minLength: 0)
            Image.system.chevron
                .font(.footnote.weight(.semibold))
        }
        .foregroundStyle(Color.zazuna.onAccent)
        .padding(.vertical, Metrics.spaceS)
    }
}
