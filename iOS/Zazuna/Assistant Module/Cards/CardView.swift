//
//  CardView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct CardView: View {
    let item: CardItem
    let actions: CardActions
    let isLocked: Bool
    let canPost: Bool
    let canRun: Bool
    
    var body: some View {
        content
            .padding(Metrics.cardInset)
            .frame(maxWidth: .infinity, alignment: .leading)
            .chatSurface()
            .accessibilityElement(children: .contain)
            .accessibilityLabel(item.summary, isEnabled: !item.hasHeading)
    }
}

// MARK: - Builder
extension CardView {
    @ViewBuilder
    private var content: some View {
        switch item {
        case .answer(let item): AnswerCardView(item: item, actions: actions, isLocked: isLocked)
        case .review(let item): ReviewCardView(item: item, actions: actions, isLocked: isLocked || !canPost)
        case .show(let item): ShowCardView(item: item, actions: actions, isLocked: isLocked)
        case .drafts(let item): DraftsCardView(item: item, actions: actions)
        case .change(let item): ChangeCardView(item: item, actions: actions)
        case .action(let item): ActionCardView(item: item, actions: actions, canRun: canRun)
        case .deletion(let item): DeletionCardView(item: item, actions: actions, canRun: canRun)
        case .link(let item): LinkCardView(item: item, actions: actions)
        }
    }
}
