//
//  GoalMoveRow.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct GoalMoveRow: View {
    let item: GoalMoveItem
    
    var body: some View {
        content
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(item.accessibilityLabel)
    }
}

// MARK: - Builder
extension GoalMoveRow {
    private var content: some View {
        ListRow(height: .avatar, valueShare: Metrics.moneyShare) {
            TintedIcon(image: image, color: item.color)
        } title: {
            RowTitles(title: item.title, subtitle: item.subtitle, subtitleImage: item.income?.planID != nil ? Image.system.recurring : nil)
        } value: {
            RowValue(
                money: item.amount,
                subtitle: item.convertedText,
                moneyColor: item.isDeposit ? Color.zazuna.income : Color.zazuna.mainText
            )
        }
    }
}

// MARK: - Logic
extension GoalMoveRow {
    private var image: Image {
        item.income == nil ? Image.system.goalMove(item.move.kind) : Image.system.category(item.category)
    }
}
