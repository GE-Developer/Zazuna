//
//  FooterLink.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct FooterLink: View {
    let title: String
    let hint: String
    let action: () -> Void
    
    private let hitInset: CGFloat = 9
    
    var body: some View {
        Button(action: action) {
            content
        }
        .buttonStyle(.pressableText)
        .pointerHighlight(.capsule)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityHint(hint)
        .accessibilityAddTraits(.isButton)
    }
}

// MARK: - Builder
extension FooterLink {
    private var content: some View {
        HStack(alignment: .firstTextBaseline, spacing: Metrics.spaceXS) {
            Text(title)
                .foregroundStyle(Color.zazuna.mainText)
                .fitsOneLine()
            
            ExpandMark(font: .caption2.weight(.bold))
        }
        .font(.footnote)
        .fixedSize()
        .padding(.horizontal, 10)
        .padding(.vertical, Metrics.spaceXS)
        .contentShape(.capsule)
        .tapArea(height: hitInset)
    }
}
