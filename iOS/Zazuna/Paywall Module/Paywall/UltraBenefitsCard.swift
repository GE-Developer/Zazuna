//
//  UltraBenefitsCard.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct UltraBenefitsCard: View {
    let everythingTitle: String
    let everythingLabel: String
    let familyTitle: String
    let familyMessage: String
    
    private let benefits = PremiumBenefit.allCases
    
    var body: some View {
        content
    }
}

// MARK: - Builder
extension UltraBenefitsCard {
    private var content: some View {
        VStack(alignment: .leading, spacing: Metrics.spaceL) {
            everything
            Rectangle()
                .fill(Color.zazuna.hairline)
                .frame(height: Metrics.slotLine)
            family
        }
        .padding(Metrics.cardInset)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.zazuna.groupBackground, in: .rect(cornerRadius: Metrics.cardRadius))
    }
    
    private var everything: some View {
        VStack(alignment: .leading, spacing: Metrics.spaceS) {
            HStack(spacing: Metrics.iconSpacing) {
                icon(Image.system.premium)
                Text(everythingTitle)
                    .font(.headline)
                    .foregroundStyle(Color.zazuna.mainText)
            }
            
            ViewThatFits(in: .horizontal) {
                glyphs(spacing: Metrics.blockSpacing)
                glyphs(spacing: Metrics.spaceS)
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Color.zazuna.secondaryText)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(everythingLabel)
        }
    }
    
    private var family: some View {
        VStack(alignment: .leading, spacing: Metrics.spaceM) {
            HStack(alignment: .top, spacing: Metrics.iconSpacing) {
                icon(Image.system.family)
                
                VStack(alignment: .leading, spacing: Metrics.spaceXXS) {
                    Text(familyTitle)
                        .font(.headline)
                        .foregroundStyle(Color.zazuna.mainText)
                    Text(familyMessage)
                        .font(.subheadline)
                        .foregroundStyle(Color.zazuna.secondaryText)
                }
            }
            .accessibilityElement(children: .combine)
            
            FamilyStrip()
        }
    }
    
    private func glyphs(spacing: CGFloat) -> some View {
        HStack(spacing: spacing) {
            ForEach(benefits) { benefit in
                Image.system.benefit(benefit)
            }
        }
        .padding(.leading, Metrics.iconSlot + Metrics.iconSpacing)
    }
    
    private func icon(_ image: Image) -> some View {
        image
            .font(.title3.weight(.semibold))
            .foregroundStyle(Gradient.accent)
            .frame(width: Metrics.iconSlot)
            .accessibilityHidden(true)
    }
}
