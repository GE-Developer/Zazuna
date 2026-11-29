//
//  BrandLogo.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct BrandLogo: View {
    let size: CGFloat
    var isHero = false
    
    var body: some View {
        content
            .accessibilityHidden(true)
    }
}

// MARK: - Builder
extension BrandLogo {
    private var content: some View {
        Image.brandLogo
            .resizable()
            .interpolation(.high)
            .scaledToFit()
            .frame(width: size, height: size)
            .shadow(color: isHero ? Color.zazuna.shadow : Color.zazuna.clear, radius: 14, y: 8)
            .background {
                if isHero {
                    Circle()
                        .fill(Gradient.halo(radius: size))
                        .frame(width: size * 2, height: size * 2)
                }
            }
    }
}
