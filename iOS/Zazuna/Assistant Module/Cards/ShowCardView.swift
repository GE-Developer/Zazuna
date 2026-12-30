//
//  ShowCardView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct ShowCardView: View {
    let item: ShowCardItem
    let actions: CardActions
    let isLocked: Bool
    
    var body: some View {
        content
    }
}

// MARK: - Builder
extension ShowCardView {
    private var content: some View {
        VStack(alignment: .leading, spacing: Metrics.spaceL) {
            if let target = item.target {
                CardRowView(item: target, open: actions.open)
            }
            
            if let emptyText = item.emptyText {
                Text(emptyText)
                    .font(.subheadline)
                    .foregroundStyle(Color.zazuna.secondaryText)
            }
            
            if !item.sections.isEmpty {
                VStack(alignment: .leading, spacing: Metrics.spaceXL) {
                    ForEach(item.sections) { section($0) }
                }
            }
            
            if let turnOn = item.turnOn {
                CardButton(item: turnOn, action: { actions.tap(item.id, $0) })
            }
            
            if let refresh = item.refresh {
                CardAgeLine(text: refresh.text, title: refresh.title, action: { actions.rerun(item.id, refresh.op) })
                    .disabled(isLocked)
            }
        }
    }
    
    private func section(_ section: ShowSectionItem) -> some View {
        VStack(alignment: .leading, spacing: Metrics.spaceL) {
            header(of: section)
            
            if !section.figures.isEmpty {
                CardFiguresView(items: section.figures)
            }
            
            if !section.rows.isEmpty {
                list(of: section)
            }
        }
    }
    
    @ViewBuilder
    private func header(of section: ShowSectionItem) -> some View {
        if let title = section.title, let total = section.total {
            VStack(alignment: .leading, spacing: Metrics.spaceXXS) {
                if let verdict = section.verdict {
                    CardTitle(title: verdict)
                }
                
                CardTotalView(title: title, amount: total, notes: section.notes, period: section.period)
            }
        } else {
            if let title = section.title {
                CardTitle(title: title)
            }
            
            if !section.notes.isEmpty {
                Text(section.notes.joined(separator: "\n"))
                    .font(.subheadline)
                    .foregroundStyle(Color.zazuna.secondaryText)
                    .textSelection(.enabled)
            }
        }
    }
    
    private func list(of section: ShowSectionItem) -> some View {
        CardRowsView(
            items: section.rows,
            shownCount: item.shownCount,
            moreTitle: section.moreTitle,
            dividerInset: dividerInset(of: section.rows),
            link: link(of: section),
            note: section.leftNote
        ) { row, position in
            CardRowView(item: row, position: position, open: actions.open)
        }
    }
}

// MARK: - Logic
extension ShowCardView {
    private func dividerInset(of rows: [CardRowItem]) -> CGFloat? {
        if rows.contains(where: { $0.isHistory }) { return nil }
        return rows.contains { $0.openedRef != nil } ? Metrics.iconSlot + Metrics.iconSpacing : 0
    }
    
    private func link(of section: ShowSectionItem) -> (title: String, action: @MainActor () -> Void)? {
        guard let screen = section.screen else { return nil }
        return (title: section.screenTitle, action: { actions.link(screen) })
    }
}
