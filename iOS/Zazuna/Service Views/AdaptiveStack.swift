//
//  AdaptiveStack.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct AdaptiveStack<Leading: View, Trailing: View>: View {
    var alignment = VerticalAlignment.center
    
    var valueShare: CGFloat?
    
    @ViewBuilder let leading: Leading
    @ViewBuilder let trailing: Trailing
    
    var body: some View {
        content
    }
}

// MARK: - Builder
extension AdaptiveStack {
    @ViewBuilder
    private var content: some View {
        if let valueShare {
            TitleValueLayout(valueShare: valueShare) {
                leading
                trailing
                    .multilineTextAlignment(.trailing)
            }
        } else {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: alignment, spacing: 0) {
                    leading
                        .fixedSize(horizontal: true, vertical: false)
                    Spacer(minLength: Metrics.spaceS)
                    trailing
                        .fixedSize(horizontal: true, vertical: false)
                        .multilineTextAlignment(.trailing)
                }
                
                VStack(alignment: .leading, spacing: Metrics.spaceXXS) {
                    leading
                    trailing
                        .multilineTextAlignment(.leading)
                        .environment(\.isStacked, true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
}
