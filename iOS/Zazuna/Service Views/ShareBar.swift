//
//  ShareBar.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct ShareBar<Segment: View>: View {
    @Environment(\.colorSchemeContrast) private var contrast
    
    let shares: [CostShare]
    var hitInset: CGFloat = 0
    
    @ViewBuilder let segment: (CostShare) -> Segment
    
    private let barHeight: CGFloat = 12
    private let minSegment: CGFloat = 4
    
    var body: some View {
        content
            .accessibilityHidden(true)
    }
}

// MARK: - Builder
extension ShareBar {
    private var content: some View {
        ShareBarLayout(fractions: shares.map(\.fraction), gap: gap, minSegment: minSegment) {
            ForEach(shares) { segment($0) }
        }
        .frame(height: barHeight + hitInset * 2)
        .background { track }
        .mask { Capsule().frame(height: barHeight) }
        .padding(.vertical, -hitInset)
    }
    
    private var track: some View {
        Capsule()
            .fill(Color.zazuna.groupBackground)
            .frame(height: barHeight)
    }
}

// MARK: - Logic
extension ShareBar {
    private var gap: CGFloat {
        contrast == .increased ? 3 : 2
    }
}
