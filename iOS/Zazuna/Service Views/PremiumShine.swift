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
    
    private let motion = MotionManager.shared
    
    var body: some View {
        Gradient.premiumFill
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
                .phaseAnimator([false, true]) { band, isEnd in
                    band.offset(x: isEnd ? proxy.size.width * 1.3 : -proxy.size.width * 0.5)
                } animation: { isEnd in
                    isEnd ? .easeInOut(duration: 1.6).delay(2.5) : nil
                }
        }
        .allowsHitTesting(false)
    }
}

// MARK: - Logic
extension PremiumShine {
    private var isShining: Bool {
        !reduceMotion && motion.canAnimateBackground && contrast == .standard
    }
}
