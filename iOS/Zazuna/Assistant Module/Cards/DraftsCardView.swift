//
//  DraftsCardView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct DraftsCardView: View {
    let item: DraftsCardItem
    let actions: CardActions
    
    var body: some View {
        content
    }
}

// MARK: - Builder
extension DraftsCardView {
    private var content: some View {
        VStack(alignment: .leading, spacing: Metrics.spaceM) {
            CardRowsView(items: item.rows, moreTitle: item.moreTitle, isCollapsible: item.button == nil) { row, _ in
                DraftRow(
                    item: row,
                    goals: item.goals,
                    goalTitle: item.goalTitle,
                    newGoalTitle: item.newGoalTitle,
                    tap: { tap($0) },
                    edit: actions.edit
                )
            }
            
            if let button = item.button {
                CardButton(item: button, action: { tap($0) })
            }
        }
    }
}

// MARK: - Logic
extension DraftsCardView {
    private func tap(_ tap: CardTap) {
        actions.tap(item.id, tap)
    }
}
