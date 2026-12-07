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
    
    init(payment: DebtPayment) {
        _vm = State(initialValue: DebtPaymentFormViewModel(payment: payment))
    }
    
    var body: some View {
        content
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
            .debtPaymentAlerts(vm.actions)
            .paywall($vm.paywall)
            .closeWhenDeleted(vm.isDeleted)
    }
}

// MARK: - Builder
extension DebtPaymentFormView {
    private var content: some View {
        Form {
            PreviewSection {
                DebtRow(item: vm.previewItem)
            }
            
            AmountSection(titles: vm.titles, isCurrencyShown: false, hint: vm.hint, amount: $vm.amount, currency: $vm.payment.currencyCode, focus: $focus)
            date
            NoteSection(title: vm.titles.note, text: $vm.payment.note, focus: $focus) {}
            
            if !vm.isNew {
                DeleteSection(title: vm.deleteTitle, action: vm.requestDelete)
            }
        }
        .inputForm(focus: $focus, titles: vm.titles, canSave: vm.canSave, hasChanges: vm.hasChanges, save: vm.save) { dismiss() }
    }
    
    private var date: some View {
        Section {
            DatePicker(vm.titles.date, selection: $vm.payment.day, in: ...vm.today, displayedComponents: .date)
                .rowHeight(.field)
        }
        .listRowBackground(Color.zazuna.groupBackground)
    }
    
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .principal) {
            FormPrincipal(title: vm.title, subtitle: vm.subtitle)
        }
    }
}
