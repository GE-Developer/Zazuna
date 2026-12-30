//
//  ReplyLineRow.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct ReplyLineRow: View {
    let item: ReplyItem
    let starters: [StarterItem]
    let isEnabled: @MainActor (StarterItem) -> Bool
    let start: @MainActor (StarterItem) -> Void
    
    var body: some View {
        content
    }
}

// MARK: - Builder
extension ReplyLineRow {
    private var content: some View {
        VStack(alignment: .leading, spacing: Metrics.spaceS) {
            MessageBubble {
                Text(item.text)
                    .foregroundStyle(Color.zazuna.mainText)
                    .multilineTextAlignment(.leading)
                    .textSelection(.enabled)
            }
            
            if !starters.isEmpty {
                FollowUpChips(items: starters, title: { $0.title }, isEnabled: { isEnabled($0) }, select: { start($0) })
            }
        }
    }
}
