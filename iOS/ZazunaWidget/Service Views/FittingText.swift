//
//  FittingText.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct FittingText: View {
    let text: String
    let shortText: String
    var money: String?
    var spokenText: String?
    
    var body: some View {
        content
            .lineLimit(1)
            .accessibilityLabel(spokenText ?? text)
    }
}

// MARK: - Builder
extension FittingText {
    private var content: some View {
        ViewThatFits(in: .horizontal) {
            Text(text)
            Text(shortText)
            
            if let money {
                Text(money)
                    .minimumScaleFactor(Metrics.moneyScale)
            }
        }
    }
}
