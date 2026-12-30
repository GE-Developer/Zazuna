//
//  SwipeablePaymentRow.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct SwipeablePaymentRow: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    
    let item: PaymentItem
    let actions: PaymentActions
    var isHighlighted = false
    var position = RowPosition.single
    
    var body: some View {
        content
            .swipeActions(edge: .leading, allowsFullSwipe: false) { activityButton.tint(Color.zazuna.warning) }
            .contentShape(.dragPreview, .rect(cornerRadius: Metrics.rowPreviewRadius, style: .continuous))
            .listRowBackground(RowBackground(position: position, color: backgroundColor).animation(.feedback, value: isHighlighted))
    }
}

// MARK: - Builder
extension SwipeablePaymentRow {
    private var content: some View {
        ActionRow(
            deleteTitle: actions.deletion.title,
            open: { actions.show(item.payment) },
            delete: { actions.requestDelete(item.payment) }
        ) {
            PaymentRow(item: item)
        } menu: {
            menu
        }
    }
    
    @ViewBuilder
    private var menu: some View {
        IconButton(title: actions.titles.edit, image: Image.system.edit, action: { actions.edit(item.payment) })
        
        if actions.canMarkPaid(item.payment) {
            IconButton(title: actions.markPaidTitle, image: Image.system.paid, action: { actions.markPaid(item.payment) })
        }
        
        activityButton
    }
    
    private var activityButton: some View {
        IconButton(
            title: item.payment.activityTitle,
            image: Image.system.activity(isActive: !item.payment.isArchived),
            action: { toggleActivity() }
        )
    }
}

// MARK: - Logic
extension SwipeablePaymentRow {
    private var backgroundColor: Color {
        isHighlighted ? Color.zazuna.selection(.tone(.hamster), isDark: colorScheme == .dark) : Color.zazuna.groupBackground
    }
    
    private func toggleActivity() {
        withAnimation(.zazuna(reduceMotion: reduceMotion)) {
            _ = actions.toggleActivity(of: item.payment)
        }
    }
}
