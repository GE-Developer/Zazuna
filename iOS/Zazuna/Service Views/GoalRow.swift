//
//  GoalRow.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct GoalRow: View {
    let item: GoalItem
    var placeholder = ""
    var placeholderLabel = ""
    
    private let progressHeight: CGFloat = 4
    
    var body: some View {
        content
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(isNameEmpty ? placeholderLabel : item.accessibilityLabel)
    }
}

// MARK: - Builder
extension GoalRow {
    private var content: some View {
        VStack(alignment: .leading, spacing: 6) {
            ListRow(height: .avatar, valueShare: Metrics.moneyShare) {
                TintedIcon(image: Image.system.goal(item.goal.icon), color: iconColor)
            } title: {
                RowTitles(title: isNameEmpty ? placeholder : item.goal.name, subtitle: item.subtitle, subtitleColor: subtitleColor)
            } value: {
                RowValue(money: item.saved, subtitle: item.targetText, moneyColor: moneyColor)
            }
            
            if let progress = item.progress {
                ProgressLine(fraction: progress, color: progressColor, height: progressHeight)
                    .padding(.leading, Metrics.iconSlot + Metrics.iconSpacing)
            }
        }
    }
}

// MARK: - Logic
extension GoalRow {
    private var isNameEmpty: Bool {
        item.goal.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
    
    private var iconColor: ShareColor {
        item.status == .completed ? .category(index: nil) : item.color
    }
    
    private var progressColor: Color {
        item.status == .reached ? Color.zazuna.income : Color.zazuna.share(item.color)
    }
    
    private var moneyColor: Color {
        item.status == .completed ? Color.zazuna.secondaryText : Color.zazuna.mainText
    }
    
    private var subtitleColor: Color {
        switch item.status {
        case .reached: Color.zazuna.income
        case .overdue: Color.zazuna.warning
        case .saving, .completed: Color.zazuna.secondaryText
        }
    }
}
