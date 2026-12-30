//
//  PointView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct PointView: View {
    let item: PointItem
    
    var body: some View {
        content
            .accessibilityElement(children: .combine)
    }
}

// MARK: - Builder
extension PointView {
    private var content: some View {
        VStack(alignment: .leading, spacing: Metrics.spaceXXS) {
            HStack(alignment: .firstTextBaseline, spacing: Metrics.spaceS) {
                image
                    .frame(width: Metrics.spaceXL)
                    .foregroundStyle(item.kind == .income ? Color.zazuna.income : Color.zazuna.accent)
                    .accessibilityHidden(true)
                
                Text(WordsBubble.attributed(item.title, font: .subheadline))
            }
            .font(.subheadline.weight(.semibold))
            
            Text(WordsBubble.attributed(item.text, font: .subheadline))
                .font(.subheadline)
        }
        .foregroundStyle(Color.zazuna.mainText)
    }
}

// MARK: - Logic
extension PointView {
    private var image: Image {
        switch item.kind {
        case .spending: Image.system.spends
        case .category: Image.system.category
        case .income: Image.system.income
        case .subscription: Image.system.recurring
        case .goal: Image.system.goal(.star)
        case .tip: Image.system.tip
        }
    }
}
