//
//  PremiumSymbol.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct PremiumSymbol: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    
    private let motion = MotionManager.shared
    
    var body: some View {
        Image.system.premium
            .imageScale(.large)
            .fontWeight(.semibold)
            .symbolEffect(.breathe, isActive: !reduceMotion && motion.canAnimateBackground)
            .accessibilityHidden(true)
    }
}
