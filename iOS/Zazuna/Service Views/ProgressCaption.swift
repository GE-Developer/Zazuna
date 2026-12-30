//
//  ProgressCaption.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct ProgressCaption: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    
    let doneTitle: String?
    let caption: String?
    let progress: Double?
    let color: Color
    
    var body: some View {
        content
    }
}

// MARK: - Builder
extension ProgressCaption {
    private var content: some View {
        VStack(spacing: Metrics.blockSpacing) {
            if let doneTitle {
                Text(doneTitle)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.zazuna.income)
                    .fitsOneLine()
                    .capsuleBackground()
            } else if let caption {
                CostCaption(title: caption)
            }
            
            if let progress {
                ProgressLine(fraction: progress, color: color, height: Metrics.progressHeight)
                    .padding(.horizontal, Metrics.cardInset)
                    .animation(.zazuna(reduceMotion: reduceMotion), value: progress)
            }
        }
    }
}
