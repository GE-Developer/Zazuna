//
//  ReviewCardView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct ReviewCardView: View {
    let item: ReviewCardItem
    let actions: CardActions
    let isLocked: Bool
    
    var body: some View {
        content
    }
}

// MARK: - Builder
extension ReviewCardView {
    private var content: some View {
        VStack(alignment: .leading, spacing: Metrics.spaceL) {
            if let emptyText = item.emptyText {
                empty(emptyText)
            } else if let total = item.total {
                CardTotalView(title: item.title, amount: total, notes: item.notes, period: item.period)
                
                if !item.figures.isEmpty {
                    CardFiguresView(items: item.figures)
                }
                
                if let categories = item.categories {
                    ShareListView(item: categories, hint: item.recordsHint, open: actions.records)
                }
            }
            
            if let ageText = item.ageText {
                CardAgeLine(text: ageText, title: item.againTitle, action: { actions.post(item.question) })
                    .disabled(isLocked)
            }
        }
    }
    
    @ViewBuilder
    private func empty(_ text: String) -> some View {
        Text(text)
            .font(.subheadline)
            .foregroundStyle(Color.zazuna.secondaryText)
        
        if !item.months.isEmpty {
            FlowLayout(spacing: Metrics.spaceS) {
                ForEach(item.months) { month in
                    Button(action: { actions.post(month.question) }) {
                        CardChipLabel(title: month.title)
                    }
                    .buttonStyle(.pressable)
                    .pointerHighlight(.rect(cornerRadius: Metrics.hitTarget / 2))
                    .accessibilityLabel(month.question)
                }
            }
            .disabled(isLocked)
            .opacity(isLocked ? Metrics.disabledOpacity : 1)
            .animation(.feedback, value: isLocked)
        }
    }
}
