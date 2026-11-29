//
//  PremiumBenefitRow.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct PremiumBenefitRow: View {
    let benefit: PremiumBenefit
    
    var body: some View {
        content
            .accessibilityElement(children: .combine)
    }
}

// MARK: - Builder
extension PremiumBenefitRow {
    private var content: some View {
        HStack(alignment: .top, spacing: Metrics.iconSpacing) {
            Image.system.benefit(benefit)
                .font(.title3.weight(.semibold))
                .foregroundStyle(Gradient.premium)
                .frame(width: Metrics.iconSlot)
            
            VStack(alignment: .leading, spacing: 2) {
                Text(benefit.title)
                    .font(.headline)
                    .foregroundStyle(Color.zazuna.mainText)
                Text(benefit.message)
                    .font(.subheadline)
                    .foregroundStyle(Color.zazuna.secondaryText)
            }
        }
    }
}
