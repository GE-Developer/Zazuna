//
//  PremiumShine.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct PremiumShine: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorSchemeContrast) private var contrast
    
    @State private var isSwept = false
    
    var isFaceted = false
    
    private let motion = MotionManager.shared
    
    var body: some View {
        Gradient.accent
            .overlay {
                if isFaceted {
                    FacetFinish()
                }
            }
            .overlay {
                if isShining {
                    shine
                }
            }
            .clipped()
            .accessibilityHidden(true)
    }
}

// MARK: - Builder
extension PremiumShine {
    private var shine: some View {
        GeometryReader { proxy in
            Gradient.premiumShine
                .frame(width: proxy.size.width * 0.35, height: proxy.size.height * 3)
                .rotationEffect(.degrees(20))
                .offset(y: -proxy.size.height)
                .offset(x: isSwept ? proxy.size.width * 1.3 : -proxy.size.width * 0.5)
        }
        .allowsHitTesting(false)
        .onAppear { sweep() }
    }
}

// MARK: - Logic
extension PremiumShine {
    private var isShining: Bool {
        !reduceMotion && motion.canAnimateBackground && contrast == .standard
    }
    
    private func sweep() {
        withAnimation(.sweep) { isSwept = true }
    }
}
