//
//  FooterLink.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct FooterLink: View {
    let title: String
    var money: MoneyStrings?
    var isIncome = false
    let image: Image
    let hint: String
    var label: String?
    let action: () -> Void
    
    private let hitInset: CGFloat = 9
    
    var body: some View {
        Button(action: action) {
            content
        }
        .buttonStyle(.plain)
        .pointerHighlight(.capsule)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label ?? [title, money?.full].compactMap(\.self).joined(separator: ", "))
        .accessibilityHint(hint)
        .accessibilityAddTraits(.isButton)
    }
}

// MARK: - Builder
extension FooterLink {
    private var content: some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            Text(title)
                .foregroundStyle(Color.zazuna.mainText)
                .fitsOneLine()
            
            if let money {
                MoneyLabel(money: money)
                    .fontDesign(.monospaced)
                    .foregroundStyle(isIncome ? Color.zazuna.income : Color.zazuna.mainText)
            }
            
            image
                .font(.caption2.weight(.bold))
                .foregroundStyle(Color.zazuna.secondaryText)
        }
        .font(.footnote)
        .fixedSize()
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
        .contentShape(.capsule)
        .tapArea(height: hitInset)
    }
}
