//
//  IntroSection.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct IntroSection: View {
    let image: Image
    var title: String?
    let message: String
    
    private let iconSize: CGFloat = 52
    
    var body: some View {
        Section {
            VStack(spacing: Metrics.blockSpacing) {
                image
                    .font(.title2)
                    .foregroundStyle(Color.zazuna.accent)
                    .frame(width: iconSize, height: iconSize)
                    .background(Color.zazuna.groupBackground, in: .rect(cornerRadius: Metrics.controlRadius))
                    .accessibilityHidden(true)
                
                VStack(spacing: Metrics.spaceS) {
                    if let title {
                        Text(title)
                            .font(.title2.weight(.semibold))
                            .accessibilityAddTraits(.isHeader)
                    }
                    
                    Text(message)
                        .font(.subheadline)
                }
                .foregroundStyle(Color.zazuna.mainText)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity)
            .listRowBackground(Color.zazuna.clear)
        }
    }
}
