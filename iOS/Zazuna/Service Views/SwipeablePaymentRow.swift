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
            .swipeActions(edge: .trailing) { deleteButton().tint(Color.zazuna.destructive) }
            .swipeActions(edge: .leading, allowsFullSwipe: false) { activityButton.tint(Color.zazuna.warning) }
            .contextMenu { menu }
            .contentShape(.dragPreview, .rect(cornerRadius: Metrics.rowPreviewRadius, style: .continuous))
            .listRowInsets(EdgeInsets())
            .listRowBackground(RowBackground(position: position, color: backgroundColor).animation(.zazuna(reduceMotion: reduceMotion), value: isHighlighted))
    }
}

// MARK: - Builder
extension SwipeablePaymentRow {
    private var content: some View {
        Button(action: { actions.show(item.payment) }) {
            PaymentRow(item: item)
                .rowPadding()
        }
    }
    
    @ViewBuilder
    private var menu: some View {
        Button(action: { actions.edit(item.payment) }) {
            IconLabel(title: actions.editTitle, image: Image.system.edit)
        }
        
        if actions.canMarkPaid(item.payment) {
            Button(action: { actions.markPaid(item.payment) }) {
                IconLabel(title: actions.markPaidTitle, image: Image.system.paid)
            }
        }
        
        activityButton
        deleteButton(role: .destructive)
    }
    
    private var activityButton: some View {
        Button(action: toggleActivity) {
            IconLabel(
                title: actions.activityTitle(for: item.payment),
                image: Image.system.activity(isActive: !item.payment.isArchived)
            )
        }
    }
    
    private func deleteButton(role: ButtonRole? = nil) -> some View {
        Button(role: role, action: { actions.requestDelete(item.payment) }) {
            IconLabel(title: actions.deletion.title, image: Image.system.trash)
        }
    }
}

// MARK: - Logic
extension SwipeablePaymentRow {
    private var backgroundColor: Color {
        isHighlighted ? Color.zazuna.selection(.tone(.hamster), isDark: colorScheme == .dark) : Color.zazuna.groupBackground
    }
    
    private func toggleActivity() {
        withAnimation(.zazuna(reduceMotion: reduceMotion)) {
            actions.toggleActivity(of: item.payment)
        }
    }
}
