//
//  FamilyStrip.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct FamilyStrip: View {
    private let members = 5
    
    var body: some View {
        content
            .accessibilityHidden(true)
    }
}

// MARK: - Builder
extension FamilyStrip {
    private var content: some View {
        ViewThatFits(in: .horizontal) {
            strip(size: Metrics.familyTile)
            strip(size: Metrics.familyTileCompact)
        }
    }
    
    private func strip(size: CGFloat) -> some View {
        HStack(spacing: Metrics.spaceS) {
            owner(size: size)
            
            ForEach(0..<members, id: \.self) { _ in
                TintedSymbol(image: Image.system.member, size: size)
            }
        }
    }
    
    private func owner(size: CGFloat) -> some View {
        Image.system.member
            .font(.system(size: size * Metrics.symbolScale, weight: .medium))
            .foregroundStyle(Color.zazuna.onAccent)
            .frame(width: size, height: size)
            .background {
                Gradient.accent
                    .overlay { FacetFinish() }
                    .clipShape(.rect(cornerRadius: size * Metrics.symbolCornerShare))
            }
    }
}
