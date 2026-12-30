//
//  LinkCardView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct LinkCardView: View {
    let item: LinkItem
    let actions: CardActions
    
    var body: some View {
        content
    }
}

// MARK: - Builder
extension LinkCardView {
    @ViewBuilder
    private var content: some View {
        if let link = item.link {
            Button(action: { actions.link(link) }) {
                label
            }
            .buttonStyle(.pressableWide)
            .pointerHighlight(.rect(cornerRadius: Metrics.cardRadius))
            .padding(-Metrics.cardInset)
        } else {
            Text(item.title)
                .font(.subheadline)
                .foregroundStyle(Color.zazuna.secondaryText)
        }
    }
    
    private var label: some View {
        HStack(spacing: 0) {
            Text(item.title)
                .foregroundStyle(Color.zazuna.mainText)
                .multilineTextAlignment(.leading)
            
            Spacer(minLength: Metrics.spaceS)
            
            Image.system.chevron
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Color.zazuna.secondaryText)
                .accessibilityHidden(true)
        }
        .frame(minHeight: Metrics.hitTarget)
        .padding(Metrics.cardInset)
        .contentShape(.rect)
    }
}
