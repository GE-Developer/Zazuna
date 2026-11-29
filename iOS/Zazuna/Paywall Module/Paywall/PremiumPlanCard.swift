//
//  PremiumPlanCard.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct PremiumPlanCard: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    
    let title: String
    let message: String
    let price: String
    let badge: String?
    let isSelected: Bool
    let action: () -> Void
    
    private let radius: CGFloat = 20
    
    var body: some View {
        Button(action: action) {
            content
        }
        .buttonStyle(.plain)
        .pointerHighlight(.rect(cornerRadius: radius))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

// MARK: - Builder
extension PremiumPlanCard {
    private var content: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                if let badge {
                    badgeLabel(badge)
                }
                
                Text(title)
                    .font(.headline)
                    .foregroundStyle(Color.zazuna.mainText)
                Text(message)
                    .font(.footnote)
                    .foregroundStyle(Color.zazuna.secondaryText)
            }
            .multilineTextAlignment(.leading)
            
            Spacer(minLength: 0)
            
            Text(price)
                .font(.title3.bold())
                .foregroundStyle(Color.zazuna.mainText)
                .fixedSize()
        }
        .padding(Metrics.cardInset)
        .background(Color.zazuna.groupBackground, in: .rect(cornerRadius: radius))
        .overlay { border }
        .contentShape(.rect(cornerRadius: radius))
        .scaleEffect(isSelected ? 1 : 0.97)
        .animation(.zazuna(reduceMotion: reduceMotion), value: isSelected)
    }
    
    private var border: some View {
        RoundedRectangle(cornerRadius: radius)
            .strokeBorder(Gradient.premium, lineWidth: 2.5)
            .opacity(isSelected ? 1 : 0)
    }
    
    private func badgeLabel(_ badge: String) -> some View {
        Text(badge)
            .font(.caption.bold())
            .foregroundStyle(Color.zazuna.white)
            .fitsOneLine()
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(Gradient.premiumFill, in: .capsule)
    }
}
