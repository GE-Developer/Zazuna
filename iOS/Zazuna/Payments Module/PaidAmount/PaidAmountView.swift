//
//  PaidAmountView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct PaidAmountView: View {
    @Environment(\.dismiss) private var dismiss
    
    @State private var vm: PaidAmountViewModel
    
    @FocusState private var focus: InputField?
    
    init(payment: Payment, date: Date, amount: Decimal? = nil) {
        _vm = State(initialValue: PaidAmountViewModel(payment: payment, date: date, amount: amount))
    }
    
    var body: some View {
        content
            .navigationTitle(vm.title)
            .navigationBarTitleDisplayMode(.inline)
            .actionAlerts(vm.actions)
    }
}

// MARK: - Builder
extension PaidAmountView {
    private var content: some View {
        Form {
            AmountHero(
                titles: vm.titles,
                isCurrencyShown: false,
                amount: $vm.amount,
                currency: .constant(vm.currencyCode),
                focus: $focus
            )
            
            PreviewSection {
                PaymentRow(item: vm.previewItem, subtitle: vm.dateText)
            }
        }
        .inputForm(focus: $focus, titles: vm.titles, canSave: vm.canSave, hasChanges: vm.hasChanges, save: { vm.save() }) { dismiss() }
    }
}
