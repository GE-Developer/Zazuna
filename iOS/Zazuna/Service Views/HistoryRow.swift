//
//  HistoryRow.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct HistoryRow: View {
    let date: String
    let number: String
    let amount: MoneyStrings
    let dotColor: Color
    var amountColor = Color.zazuna.secondaryText
    var hasEditSlot = false
    var isEditable = false
    let isFirst: Bool
    let isLast: Bool
    
    private let dotSize: CGFloat = 9
    
    var body: some View {
        content
            .padding(.vertical, Metrics.spaceS)
            .background(alignment: .leading) { line }
            .listRowInsets(insets)
            .accessibilityElement(children: .combine)
    }
}

// MARK: - Builder
extension HistoryRow {
    private var content: some View {
        ListRow(height: .timeline, valueShare: Metrics.moneyShare) {
            dot
        } title: {
            titles
        } value: {
            HStack(spacing: 6) {
                MoneyLabel(money: amount)
                    .monospacedDigit()
                    .foregroundStyle(amountColor)
                
                if hasEditSlot {
                    Image.system.edit
                        .font(.footnote)
                        .foregroundStyle(Color.zazuna.secondaryText)
                        .opacity(isEditable ? 1 : 0)
                        .accessibilityHidden(true)
                }
            }
        }
    }
    
    private var dot: some View {
        Circle()
            .fill(dotColor)
            .frame(width: dotSize, height: dotSize)
    }
    
    private var titles: some View {
        VStack(alignment: .leading, spacing: Metrics.spaceXXS) {
            Text(date)
                .foregroundStyle(Color.zazuna.mainText)
            Text(number)
                .font(.subheadline)
                .foregroundStyle(Color.zazuna.secondaryText)
        }
        .lineLimit(2)
    }
    
    private var line: some View {
        IconSlot {
            VStack(spacing: dotSize) {
                segment(isVisible: !isFirst)
                segment(isVisible: !isLast)
            }
        }
    }
    
    private func segment(isVisible: Bool) -> some View {
        Rectangle()
            .fill(isVisible ? Color.zazuna.timeline : Color.zazuna.clear)
            .frame(width: 2)
    }
}

// MARK: - Logic
extension HistoryRow {
    private var insets: EdgeInsets {
        EdgeInsets(top: 0, leading: Metrics.cardInset, bottom: 0, trailing: Metrics.cardInset)
    }
}
