//
//  DebtFormView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct DebtFormView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    
    @State private var vm: DebtFormViewModel
    
    @FocusState private var focus: InputField?
    
    init(debt: Debt) {
        _vm = State(initialValue: DebtFormViewModel(debt: debt))
    }
    
    var body: some View {
        content
            .navigationTitle(vm.title)
            .navigationBarTitleDisplayMode(.inline)
            .debtAlerts(vm.actions)
            .paywall($vm.paywall)
            .onChange(of: vm.debt.category) { vm.selectionChanged() }
            .closeWhenDeleted(vm.isDeleted)
    }
}

// MARK: - Builder
extension DebtFormView {
    private var content: some View {
        Form {
            PreviewSection {
                DebtRow(item: vm.previewItem, placeholder: vm.titles.name, placeholderLabel: vm.unnamedTitle)
            }
            
            main
            
            AmountSection(
                titles: vm.titles,
                title: vm.amountTitle,
                isCurrencyShown: vm.isCurrencyEditable,
                hint: vm.amountHint,
                amount: $vm.amount,
                currency: $vm.debt.currencyCode,
                focus: $focus
            )
            
            dueDate
            
            if vm.isNew {
                AmountSection(
                    titles: vm.titles,
                    title: vm.initialTitle,
                    isCurrencyShown: false,
                    hint: vm.initialHint,
                    field: .saved,
                    amount: $vm.initial,
                    currency: $vm.debt.currencyCode,
                    focus: $focus
                )
            }
            
            NoteSection(title: vm.titles.note, text: $vm.debt.note, focus: $focus) {}
            
            if !vm.isNew {
                DeleteSection(title: vm.deleteTitle, action: vm.requestDelete)
            }
        }
        .inputForm(focus: $focus, titles: vm.titles, canSave: vm.canSave, hasChanges: vm.hasChanges, save: vm.save) { dismiss() }
    }
    
    private var main: some View {
        Section {
            FormTextField(title: vm.titles.name, field: .name, text: $vm.debt.name, focus: $focus)
            FormPicker(title: vm.titles.category, values: DebtCategory.allCases, selection: $vm.debt.category, label: \.title)
        } footer: {
            FormHint(text: vm.nameHint)
        }
        .listRowBackground(Color.zazuna.groupBackground)
    }
    
    private var dueDate: some View {
        Section {
            Toggle(vm.dueTitle, isOn: $vm.hasDueDate.animation(.zazuna(reduceMotion: reduceMotion)))
                .rowHeight(.field)
            
            if vm.hasDueDate {
                DatePicker(selection: $vm.dueDate, displayedComponents: .date) {
                    dueLabel
                }
                .rowHeight(.field)
            }
        }
        .listRowBackground(Color.zazuna.groupBackground)
    }
    
    private var dueLabel: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(vm.dueDateTitle)
            
            if let summary = vm.dueSummary {
                Text(summary)
                    .font(.footnote)
                    .foregroundStyle(Color.zazuna.secondaryText)
                    .contentTransition(.numericText())
            }
        }
    }
}
