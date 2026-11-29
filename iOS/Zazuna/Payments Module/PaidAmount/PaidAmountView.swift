//
//  PaidAmountView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct PaidAmountView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    
    @State private var vm: PaidAmountViewModel
    
    @FocusState private var focus: InputField?
    
    init(payment: Payment, date: Date) {
        _vm = State(initialValue: PaidAmountViewModel(payment: payment, date: date))
    }
    
    var body: some View {
        content
            .navigationTitle(vm.title)
            .navigationBarTitleDisplayMode(.inline)
            .paymentAlerts(vm.actions)
    }
}

// MARK: - Builder
extension PaidAmountView {
    private var content: some View {
        Form {
            PreviewSection {
                PaymentRow(item: vm.previewItem, subtitle: vm.dateText)
            }
            
            AmountSection(
                titles: vm.titles,
                isCurrencyShown: false,
                hint: vm.hint,
                amount: $vm.amount,
                currency: .constant(vm.currencyCode),
                focus: $focus
            )
            
            if vm.isMarked {
                DeleteSection(title: vm.unmarkTitle, action: unmark)
            }
        }
        .inputForm(focus: $focus, titles: vm.titles, canSave: vm.canSave, hasChanges: vm.hasChanges, save: vm.save) { dismiss() }
    }
}

// MARK: - Logic
extension PaidAmountView {
    private func unmark() {
        guard withAnimation(.zazuna(reduceMotion: reduceMotion), { vm.unmark() }) else { return }
        dismiss()
    }
}
