//
//  DebtFormView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct DebtFormView: View {
    @Environment(\.dismiss) private var dismiss
    
    @State private var vm: DebtFormViewModel
    
    @FocusState private var focus: InputField?
    
    init(debt: Debt, saved: Decimal? = nil, marks: Set<AIField> = []) {
        _vm = State(initialValue: DebtFormViewModel(debt: debt, saved: saved, marks: marks))
    }
    
    var body: some View {
        content
            .navigationTitle(vm.title)
            .navigationBarTitleDisplayMode(.inline)
            .actionAlerts(vm.actions)
            .paywall($vm.paywall)
            .closeWhenDeleted(vm.isDeleted)
    }
}

// MARK: - Builder
extension DebtFormView {
    private var content: some View {
        Form {
            AmountHero(
                titles: vm.titles,
                title: vm.amountTitle,
                isCurrencyShown: vm.isCurrencyEditable,
                hint: vm.amountHint,
                amount: $vm.amount,
                currency: $vm.debt.currencyCode,
                focus: $focus
            ) {
                kind
            }
            
            main
            dueDate
            
            if vm.isNew {
                AmountSection(
                    title: vm.initialTitle,
                    hint: vm.initialHint,
                    amount: $vm.initial,
                    currency: $vm.debt.currencyCode,
                    focus: $focus
                )
            }
            
            NoteSection(title: vm.titles.note, text: $vm.debt.note, focus: $focus)
            
            if !vm.isNew {
                DeleteSection(title: vm.deleteTitle, action: { vm.requestDelete() })
            }
        }
        .inputForm(
            focus: $focus,
            titles: vm.titles,
            canSave: vm.canSave,
            hasChanges: vm.hasChanges,
            currency: $vm.debt.currencyCode,
            save: { vm.save() }
        ) {
            dismiss()
        }
    }
    
    private var kind: some View {
        VStack(spacing: Metrics.spaceS) {
            SegmentedPicker(title: vm.kindTitle, values: DebtKind.allCases, selection: $vm.kind, label: { $0.title })
                .accessibilityLabel(vm.kindTitle)
                .padding(.horizontal, -Metrics.listMargin)
            
            FormHint(text: vm.hints.debtKind)
                .font(.footnote)
                .multilineTextAlignment(.center)
        }
    }
    
    private var main: some View {
        Section {
            FormTextField(title: vm.titles.name, field: .name, text: $vm.debt.name, focus: $focus)
            FormPicker(title: vm.titles.category, values: vm.categories, selection: $vm.category, label: { $0.title })
        } footer: {
            FormHint(text: vm.mainHint)
        }
        .listRowBackground(Color.zazuna.groupBackground)
    }
    
    private var dueDate: some View {
        Section {
            OptionalDateRows(
                title: vm.dueTitle,
                dateTitle: vm.dueDateTitle,
                summary: vm.dueSummary,
                isOn: $vm.hasDueDate,
                date: $vm.dueDate
            )
        } footer: {
            FormHint(text: vm.hints.date)
        }
        .listRowBackground(Color.zazuna.groupBackground)
    }
}
