//
//  PremiumPlanCard.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct PremiumPlanCard: View {
    let content: PlanCardContent
    let isSelected: Bool
    let action: () -> Void
    
    private let radius = Metrics.cardRadius
    
    var body: some View {
        Button(action: action) {
            card
        }
        .buttonStyle(.pressableWide)
        .pointerHighlight(.rect(cornerRadius: radius))
        .accessibilityLabel(content.accessibilityLabel)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

// MARK: - Builder
extension PremiumPlanCard {
    private var card: some View {
        HStack(spacing: Metrics.spaceM) {
            details
            Spacer(minLength: 0)
            price
        }
        .padding(Metrics.cardInset)
        .background(Color.zazuna.groupBackground, in: .rect(cornerRadius: radius))
        .overlay { border }
        .contentShape(.rect(cornerRadius: radius))
    }
    
    private var details: some View {
        VStack(alignment: .leading, spacing: Metrics.spaceXS) {
            if let badge = content.badge {
                badgeLabel(badge)
            }
            
            Text(content.title)
                .font(.headline)
                .foregroundStyle(Color.zazuna.mainText)
            
            if let trial = content.trial {
                Text(trial)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Gradient.accent)
            }
            
            Text(content.detail)
                .font(.footnote)
                .foregroundStyle(Color.zazuna.secondaryText)
        }
        .multilineTextAlignment(.leading)
    }
    
    private var price: some View {
        VStack(alignment: .trailing, spacing: Metrics.spaceXXS) {
            Text(content.price)
                .font(.title3.bold().monospacedDigit())
                .foregroundStyle(Color.zazuna.mainText)
                .fixedSize()
            
            if let period = content.period {
                Text(period)
                    .font(.footnote)
                    .foregroundStyle(Color.zazuna.secondaryText)
                    .fitsOneLine()
            }
        }
    }
    
    private var border: some View {
        RoundedRectangle(cornerRadius: radius)
            .strokeBorder(Gradient.accent, lineWidth: 2.5)
            .animation(.feedback) { $0.opacity(isSelected ? 1 : 0) }
    }
    
    private func badgeLabel(_ badge: String) -> some View {
        Text(badge)
            .font(.caption.bold())
            .foregroundStyle(Color.zazuna.onAccent)
            .fitsOneLine()
            .padding(.horizontal, 10)
            .padding(.vertical, Metrics.spaceXS)
            .background(Gradient.accent, in: .capsule)
    }
}
