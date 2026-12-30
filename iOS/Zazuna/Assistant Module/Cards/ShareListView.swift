//
//  ShareListView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct ShareListView: View {
    @State private var isExpanded = false
    
    let item: ShareListItem
    let hint: String
    let open: (RecordsRoute) -> Void
    
    private let haptics = HapticsManager.shared
    
    var body: some View {
        content
    }
}

// MARK: - Builder
extension ShareListView {
    private var content: some View {
        VStack(alignment: .leading, spacing: Metrics.spaceXS) {
            if bar.count > 1 {
                ShareBar(shares: bar) { Rectangle().fill(Color.zazuna.share($0.color)) }
            }
            
            VStack(spacing: 0) {
                ForEach(shownRows) { shownRow in
                    if shownRow.id != shownRows.first?.id {
                        divider
                    }
                    
                    row(shownRow)
                }
                
                if !isExpanded, let rest = item.rest {
                    divider
                    restRow(rest)
                }
            }
        }
    }
    
    private var divider: some View {
        Divider()
            .padding(.leading, Metrics.iconSlot + Metrics.iconSpacing)
    }
    
    @ViewBuilder
    private func row(_ row: ShareRowItem) -> some View {
        if let route = row.route {
            Button(action: { open(route) }) {
                line(of: row)
                    .contentShape(.rect)
            }
            .buttonStyle(.pressableWide)
            .pointerHighlight(.rect(cornerRadius: Metrics.smallRadius))
            .accessibilityLabel(row.label)
            .accessibilityHint(hint)
        } else {
            line(of: row)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(row.label)
        }
    }
    
    private func line(of row: ShareRowItem) -> some View {
        ListRow(height: .avatar, valueShare: Metrics.moneyShare) {
            TintedIcon(image: Image.system.category(row.category), color: row.color)
        } title: {
            titles(row.title, detail: row.detail)
        } value: {
            amount(row.amount, color: row.isIncome ? Color.zazuna.income : Color.zazuna.mainText)
        }
    }
    
    private func restRow(_ rest: ShareRestItem) -> some View {
        Button(action: { expand() }) {
            ListRow(height: .avatar, valueShare: Metrics.moneyShare) {
                TintedIcon(image: Image.system.moreCategories, color: .category(index: nil))
            } title: {
                HStack(alignment: .firstTextBaseline, spacing: Metrics.labelGap) {
                    titles(rest.title, detail: rest.percent)
                    ExpandMark()
                }
            } value: {
                amount(rest.amount, color: Color.zazuna.mainText)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.pressableWide)
        .pointerHighlight(.rect(cornerRadius: Metrics.smallRadius))
        .accessibilityLabel(rest.label)
    }
    
    private func titles(_ title: String, detail: String) -> some View {
        RowTitles(title: title, subtitle: detail, lines: nil)
            .padding(.vertical, Metrics.spaceXS)
    }
    
    private func amount(_ money: MoneyStrings, color: Color) -> some View {
        MoneyLabel(money: money)
            .monospacedDigit()
            .foregroundStyle(color)
    }
}

// MARK: - Logic
extension ShareListView {
    private var bar: [CostShare] {
        isExpanded ? item.allShares : item.shares
    }
    
    private var shownRows: [ShareRowItem] {
        isExpanded ? item.rows : Array(item.rows.prefix(item.shownCount))
    }
    
    private func expand() {
        isExpanded = true
        haptics.play(.selection)
    }
}
