//
//  MessageRow.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct MessageRow: View {
    @Environment(\.openURL) private var openURL
    
    let vm: AssistantViewModel
    let message: AssistantMessage
    let revision: Int
    
    var body: some View {
        VStack(alignment: .leading, spacing: vm.gap(after: message)) {
            content
            failure
        }
    }
}

// MARK: - Builder
extension MessageRow {
    @ViewBuilder
    private var content: some View {
        switch vm.item(for: message, revision: revision) {
        case .question(let question):
            QuestionBubble(item: question)
        case .reply(let reply):
            ReplyLineRow(
                item: reply,
                starters: reply.showsStarters && vm.isLatest(message) ? vm.replyStarters : [],
                isEnabled: { vm.isEnabled($0) },
                start: { vm.start($0) }
            )
        case .card(let card):
            CardView(item: card, actions: cardActions, isLocked: vm.isAnswering, canPost: vm.canPost, canRun: vm.canRun)
                .onAppear { vm.cardAppeared(card.id) }
        case .words(let words):
            WordsBubble(item: words)
        case nil:
            EmptyView()
        }
    }
    
    @ViewBuilder
    private var failure: some View {
        if let failure = vm.failure(after: message) {
            TurnFailureRow(item: failure, action: { vm.retry(failure) })
        }
    }
}

// MARK: - Logic
extension MessageRow {
    private var cardActions: CardActions {
        CardActions(
            tap: { vm.tap($1, in: $0) },
            rerun: { vm.rerun($0, with: $1) },
            run: { vm.run($0, label: $1) },
            post: { vm.post($0) },
            open: { vm.show($0) },
            edit: { vm.edit($0) },
            link: { open($0) },
            records: { vm.openedRecords = $0 }
        )
    }
    
    private func open(_ link: LinkCard) {
        guard let url = vm.url(of: link) else { return vm.link(link) }
        openURL(url)
    }
}
