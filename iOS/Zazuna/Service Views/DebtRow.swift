//
//  DebtRow.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct DebtRow: View {
    let item: DebtItem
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
extension DebtRow {
    private var content: some View {
        VStack(alignment: .leading, spacing: 6) {
            ListRow(height: .avatar, valueShare: Metrics.moneyShare) {
                TintedIcon(image: Image.system.debt(item.debt.category), color: iconColor)
            } title: {
                RowTitles(title: isNameEmpty ? placeholder : item.debt.name, subtitle: item.subtitle, subtitleColor: subtitleColor)
            } value: {
                RowValue(money: item.left, subtitle: item.totalText, moneyColor: moneyColor)
            }
            
            if let progress = item.progress {
                ProgressLine(fraction: progress, color: Color.zazuna.share(item.color), height: progressHeight)
                    .padding(.leading, Metrics.iconSlot + Metrics.iconSpacing)
            }
        }
    }
}

// MARK: - Logic
extension DebtRow {
    private var isNameEmpty: Bool {
        item.debt.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
    
    private var iconColor: ShareColor {
        item.status == .repaid ? .category(index: nil) : item.color
    }
    
    private var moneyColor: Color {
        item.status == .repaid ? Color.zazuna.secondaryText : Color.zazuna.mainText
    }
    
    private var subtitleColor: Color {
        switch item.status {
        case .repaid: Color.zazuna.income
        case .overdue: Color.zazuna.warning
        case .repaying: Color.zazuna.secondaryText
        }
    }
}
