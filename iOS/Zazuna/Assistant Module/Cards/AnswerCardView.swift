//
//  AnswerCardView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct AnswerCardView: View {
    let item: AnswerCardItem
    let actions: CardActions
    let isLocked: Bool
    
    var body: some View {
        content
    }
}

// MARK: - Builder
extension AnswerCardView {
    private var content: some View {
        VStack(alignment: .leading, spacing: Metrics.spaceM) {
            header
            
            if !item.filters.isEmpty {
                filters
            }
            
            if !item.figures.isEmpty {
                CardFiguresView(items: item.figures)
            }
            
            evidence
            
            if let all = item.all, item.rows.isEmpty {
                LinkButton(title: all.title, action: { actions.records(all.route) })
            }
            
            if let refresh = item.refresh {
                CardAgeLine(text: refresh.text, title: refresh.title, action: { rerun(refresh.op) })
                    .disabled(isLocked)
            }
        }
    }
    
    @ViewBuilder
    private var header: some View {
        if let emptyText = item.emptyText {
            CardPeriodMenu(item: item.period, isLocked: isLocked, select: { rerun($0) })
            
            Text(emptyText)
                .font(.subheadline)
                .foregroundStyle(Color.zazuna.secondaryText)
        } else {
            CardTotalView(title: item.title, amount: item.total, notes: item.notes, period: item.period, isLocked: isLocked, select: { rerun($0) })
        }
    }
    
    private var filters: some View {
        FlowLayout(spacing: Metrics.spaceS) {
            ForEach(item.filters) { filter in
                Button(action: { rerun(filter.op) }) {
                    CardChipLabel(title: filter.title, image: Image.system.close)
                }
                .buttonStyle(.pressable)
                .pointerHighlight(.rect(cornerRadius: Metrics.hitTarget / 2))
                .accessibilityLabel(filter.label)
            }
        }
        .disabled(isLocked)
    }
    
    @ViewBuilder
    private var evidence: some View {
        if let categories = item.categories {
            ShareListView(item: categories, hint: item.recordsHint, open: actions.records)
        } else if !item.groups.isEmpty {
            CardRowsView(items: item.groups, moreTitle: item.moreTitle, dividerInset: groupInset) { group, _ in
                groupRow(group)
            }
        } else if !item.rows.isEmpty {
            CardRowsView(items: item.rows, moreTitle: item.moreTitle, link: recordsLink) { row, position in
                CardRowView(item: row, position: position, open: actions.open)
            }
        }
    }
    
    @ViewBuilder
    private func groupRow(_ group: CardGroupItem) -> some View {
        if let route = group.route {
            Button(action: { actions.records(route) }) {
                line(of: group)
                    .contentShape(.rect)
            }
            .buttonStyle(.pressableWide)
            .pointerHighlight(.rect(cornerRadius: Metrics.smallRadius))
            .accessibilityHint(item.recordsHint)
        } else {
            line(of: group)
                .accessibilityElement(children: .combine)
        }
    }
    
    private func line(of group: CardGroupItem) -> some View {
        let hasIcon = group.color != nil
        
        return ListRow(height: hasIcon ? .avatar : .lines, valueShare: Metrics.moneyShare, hasIcon: hasIcon) {
            if let color = group.color {
                TintedIcon(image: Image.system.category(group.category), color: color)
            }
        } title: {
            RowTitles(title: group.title, subtitle: group.subtitle)
                .padding(.vertical, Metrics.spaceXS)
        } value: {
            RowValue(money: group.amount, subtitle: group.change, moneyColor: group.isIncome ? Color.zazuna.income : Color.zazuna.mainText)
        }
    }
}

// MARK: - Logic
extension AnswerCardView {
    private var groupInset: CGFloat {
        item.groups.contains { $0.color == nil } ? 0 : Metrics.iconSlot + Metrics.iconSpacing
    }
    
    private var recordsLink: (title: String, action: @MainActor () -> Void)? {
        guard let all = item.all else { return nil }
        return (title: all.title, action: { actions.records(all.route) })
    }
    
    private func rerun(_ op: AssistantOp) {
        actions.rerun(item.id, op)
    }
}
