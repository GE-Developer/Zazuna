//
//  PremiumRow.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct PremiumRow: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    
    let title: String
    let value: String
    
    private let motion = MotionManager.shared
    
    var body: some View {
        content
            .accessibilityElement(children: .combine)
    }
}

// MARK: - Builder
extension PremiumRow {
    private var content: some View {
        ListRow(height: .line) {
            Image.system.premium
                .imageScale(.large)
                .fontWeight(.semibold)
                .symbolEffect(.breathe, isActive: !reduceMotion && motion.canAnimateBackground)
                .accessibilityHidden(true)
        } title: {
            Text(title)
                .fontWeight(.semibold)
                .multilineTextAlignment(.leading)
                .layoutPriority(1)
        } value: {
            Text(value)
                .opacity(0.85)
        }
        .foregroundStyle(Color.zazuna.white)
    }
}
