//
//  CardRowView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct CardRowView: View {
    let item: CardRowItem
    var position = RowPosition.single
    var fillsRow = false
    let open: (TargetRef) -> Void
    
    var body: some View {
        content
    }
}

// MARK: - Builder
extension CardRowView {
    @ViewBuilder
    private var content: some View {
        if let ref = item.openedRef {
            if case .locked(_, let kind) = item.content {
                button(opening: ref)
                    .accessibilityLabel(kind.rowTitle)
                    .accessibilityHint(kind.rowHint)
            } else {
                button(opening: ref)
            }
        } else {
            insetRow
        }
    }
    
    private func button(opening ref: TargetRef) -> some View {
        Button(action: { open(ref) }) {
            insetRow
                .contentShape(.rect)
        }
        .buttonStyle(.pressableWide)
        .pointerHighlight(.rect(cornerRadius: Metrics.smallRadius))
    }
    
    @ViewBuilder
    private var insetRow: some View {
        if item.isLocked {
            row
        } else if fillsRow {
            row
                .rowPadding()
        } else {
            row
                .padding(.vertical, item.isHistory ? 0 : Metrics.spaceXS)
                .padding(.bottom, hasProgress ? Metrics.spaceXS : 0)
        }
    }
    
    @ViewBuilder
    private var row: some View {
        switch item.content {
        case .spend(let item):
            SpendRow(item: item)
        case .payment(let item, let subtitle):
            PaymentRow(item: item, subtitle: subtitle)
        case .plan(let item):
            IncomePlanRow(item: item)
        case .expected(let item):
            expectedRow(item)
        case .goal(let item):
            GoalRow(item: item)
        case .goalMove(let item):
            GoalMoveRow(item: item)
        case .debt(let item):
            DebtRow(item: item)
        case .repayment(let item, let color):
            DebtPaymentRow(item: item, color: color)
        case .asset(let item):
            AssetRow(item: item)
        case .ledgerEntry(let item):
            LedgerRow(item: item)
        case .balance(let item):
            BalanceRow(item: item)
        case .category(let category, let title, let kind):
            categoryRow(category, title: title, kind: kind)
        case .charge(let date, let number, let amount):
            HistoryRow(date: date, number: number, amount: amount, dotColor: Color.zazuna.accent, isFirst: position.roundsTop, isLast: position.roundsBottom)
        case .receipt(let status, let date, let title, let amount, let isOverdue):
            HistoryRow(
                date: date,
                number: title,
                amount: amount,
                dotColor: dotColor(of: status, isOverdue: isOverdue),
                amountColor: amountColor(of: status),
                isFirst: position.roundsTop,
                isLast: position.roundsBottom
            )
        case .value(let title, let value):
            valueRow(title: title, value: value)
        case .record(let title, let subtitle):
            RowTitles(title: title, subtitle: subtitle)
                .frame(maxWidth: .infinity, alignment: .leading)
                .rowHeight(.lines)
                .accessibilityElement(children: .combine)
        case .locked(let content, _):
            LockedRow(hasPadding: false) {
                CardRowView(item: CardRowItem(id: item.id, ref: nil, name: "", content: content), fillsRow: fillsRow, open: open)
            }
        case .deleted(let title):
            Text(title)
                .foregroundStyle(Color.zazuna.secondaryText)
                .frame(maxWidth: .infinity, alignment: .leading)
                .rowHeight(.lines)
        }
    }
    
    private func expectedRow(_ expected: ExpectedItem) -> some View {
        ExpectedRow(item: expected)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(expected.accessibilityLabel)
    }
    
    private func categoryRow(_ category: PaymentCategory, title: String, kind: String) -> some View {
        ListRow(height: .avatar) {
            TintedIcon(image: Image.system.category(category), color: .category(index: category.colorIndex))
        } title: {
            RowTitles(title: title, subtitle: kind)
        } value: {}
            .accessibilityElement(children: .combine)
    }
    
    private func valueRow(title: String, value: String) -> some View {
        AdaptiveStack {
            Text(title)
                .foregroundStyle(Color.zazuna.mainText)
        } trailing: {
            Text(value)
                .foregroundStyle(Color.zazuna.secondaryText)
        }
        .rowHeight(.lines)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Logic
extension CardRowView {
    private var hasProgress: Bool {
        switch item.content {
        case .goal, .debt: true
        default: false
        }
    }
    
    private func dotColor(of status: IncomeStatus, isOverdue: Bool) -> Color {
        switch status {
        case .expected: isOverdue ? Color.zazuna.warning : Color.zazuna.info
        case .received, .receivedOther: Color.zazuna.income
        case .skipped, .missed: Color.zazuna.timeline
        }
    }
    
    private func amountColor(of status: IncomeStatus) -> Color {
        switch status {
        case .received, .receivedOther: Color.zazuna.income
        case .expected, .skipped, .missed: Color.zazuna.secondaryText
        }
    }
}
