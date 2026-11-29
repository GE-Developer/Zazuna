//
//  CostCaption.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct CostCaption: View {
    let title: String
    var isExpandable = false
    
    private let hitInset: CGFloat = 6
    
    var body: some View {
        content
    }
}

// MARK: - Builder
extension CostCaption {
    @ViewBuilder
    private var content: some View {
        if isExpandable {
            capsule
        } else {
            text
                .foregroundStyle(Color.zazuna.secondaryText)
        }
    }
    
    private var text: some View {
        Text(title)
            .font(.subheadline.weight(.medium))
            .multilineTextAlignment(.center)
    }
    
    private var capsule: some View {
        HStack(spacing: 6) {
            text
                .foregroundStyle(Color.zazuna.mainText)
                .fitsOneLine()
            Image.system.expand
                .font(.caption.weight(.semibold))
                .foregroundStyle(Color.zazuna.secondaryText)
                .accessibilityHidden(true)
        }
        .capsuleBackground()
        .tapArea(height: hitInset)
    }
}
