//
//  ChangeValueView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct ChangeValueView: View {
    @Environment(\.isStacked) private var isStacked
    
    let before: String?
    let after: String
    
    var body: some View {
        content
            .monospacedDigit()
    }
}

// MARK: - Builder
extension ChangeValueView {
    @ViewBuilder
    private var content: some View {
        if isStacked {
            VStack(alignment: .leading, spacing: Metrics.spaceXXS) {
                beforeText
                newValue
            }
        } else {
            HStack(alignment: .firstTextBaseline, spacing: Metrics.labelGap) {
                beforeText
                newValue
            }
        }
    }
    
    private var newValue: some View {
        HStack(alignment: .firstTextBaseline, spacing: Metrics.labelGap) {
            if before != nil {
                Image.system.arrow
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.zazuna.secondaryText)
                    .accessibilityHidden(true)
            }
            
            Text(after)
                .fontWeight(.semibold)
                .foregroundStyle(Color.zazuna.mainText)
        }
    }
    
    @ViewBuilder
    private var beforeText: some View {
        if let before {
            Text(before)
                .foregroundStyle(Color.zazuna.secondaryText)
        }
    }
}
