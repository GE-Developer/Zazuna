//
//  FollowUpChips.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct FollowUpChips<Item: Identifiable>: View {
    let items: [Item]
    let title: @MainActor (Item) -> String
    let isEnabled: @MainActor (Item) -> Bool
    let select: @MainActor (Item) -> Void
    
    var body: some View {
        content
    }
}

// MARK: - Builder
extension FollowUpChips {
    private var content: some View {
        FlowLayout(spacing: Metrics.spaceS) {
            ForEach(items) { item in
                FollowUpChip(title: title(item), action: { select(item) })
                    .disabled(!isEnabled(item))
            }
        }
    }
}
