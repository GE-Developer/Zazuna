//
//  DebtPaymentFormView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct DebtPaymentFormView: View {
    @Environment(\.dismiss) private var dismiss
    
    @State private var vm: DebtPaymentFormViewModel
    
    @FocusState private var focus: InputField?
    
    init(payment: DebtPayment, marks: Set<AIField> = []) {
        _vm = State(initialValue: DebtPaymentFormViewModel(payment: payment, marks: marks))
    }
    
    var body: some View {
        content
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { FormPrincipal(title: vm.title, subtitle: vm.subtitle) }
            .actionAlerts(vm.actions)
            .paywall(Bindable(vm.actions).paywall)
            .closeWhenDeleted(vm.isDeleted)
    }
}

// MARK: - Builder
extension DebtPaymentFormView {
    private var content: some View {
        Form {
            AmountHero(titles: vm.titles, isCurrencyShown: false, hint: vm.hint, amount: $vm.amount, currency: $vm.payment.currencyCode, focus: $focus)
            
            PreviewSection(hint: vm.hints.debt) {
                DebtRow(item: vm.previewItem)
            }
            
            DateSection(title: vm.titles.date, latest: vm.today, hint: vm.hints.date, date: $vm.payment.day)
            NoteSection(title: vm.titles.note, text: $vm.payment.note, focus: $focus)
            
            if !vm.isNew {
                DeleteSection(title: vm.deleteTitle, action: { vm.requestDelete() })
            }
        }
        .inputForm(focus: $focus, titles: vm.titles, canSave: vm.canSave, hasChanges: vm.hasChanges, save: { vm.save() }) { dismiss() }
    }
}
