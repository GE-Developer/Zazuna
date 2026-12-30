//
//  BalanceFormView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct BalanceFormView: View {
    @Environment(\.dismiss) private var dismiss
    
    @State private var vm: BalanceFormViewModel
    
    @FocusState private var focus: InputField?
    
    init(draft: BalanceDraft, marks: Set<AIField> = []) {
        _vm = State(initialValue: BalanceFormViewModel(draft: draft, marks: marks))
    }
    
    var body: some View {
        content
            .navigationTitle(vm.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if let subtitle = vm.subtitle {
                    FormPrincipal(title: vm.title, subtitle: subtitle)
                }
            }
            .actionAlerts(vm.actions)
            .closeWhenDeleted(vm.isDeleted)
            .onChange(of: vm.balance, initial: true) { vm.refreshPrefill() }
    }
}

// MARK: - Builder
extension BalanceFormView {
    private var content: some View {
        Form {
            AmountHero(titles: vm.titles, hint: vm.hint, isNegative: $vm.isNegative, amount: $vm.amount, currency: $vm.currencyCode, focus: $focus)
            
            if !vm.isNew {
                DeleteSection(title: vm.deleteTitle, action: { vm.requestDelete() })
            }
        }
        .inputForm(
            focus: $focus,
            titles: vm.titles,
            canSave: vm.canSave,
            hasChanges: vm.hasChanges,
            currency: $vm.currencyCode,
            save: { vm.save() }
        ) {
            dismiss()
        }
    }
}
