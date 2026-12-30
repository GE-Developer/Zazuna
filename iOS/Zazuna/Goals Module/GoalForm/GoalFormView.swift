//
//  GoalFormView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct GoalFormView: View {
    @Environment(\.dismiss) private var dismiss
    
    @State private var vm: GoalFormViewModel
    
    @FocusState private var focus: InputField?
    
    init(goal: Goal, saved: Decimal? = nil, marks: Set<AIField> = []) {
        _vm = State(initialValue: GoalFormViewModel(goal: goal, saved: saved, marks: marks))
    }
    
    var body: some View {
        content
            .navigationTitle(vm.title)
            .navigationBarTitleDisplayMode(.inline)
            .actionAlerts(vm.actions)
            .paywall($vm.paywall)
            .onChange(of: vm.goal.icon) { vm.selectionChanged() }
            .closeWhenDeleted(vm.isDeleted)
    }
}

// MARK: - Builder
extension GoalFormView {
    private var content: some View {
        Form {
            AmountHero(
                titles: vm.titles,
                title: vm.targetTitle,
                hint: vm.hints.amount,
                amount: $vm.target,
                currency: $vm.goal.currencyCode,
                focus: $focus
            )
            
            main
            deadline
            
            if vm.isNew {
                AmountSection(
                    title: vm.initialTitle,
                    isIncome: true,
                    amount: $vm.initial,
                    currency: $vm.goal.currencyCode,
                    focus: $focus
                )
            }
            
            NoteSection(title: vm.titles.note, text: $vm.goal.note, focus: $focus)
            
            if !vm.isNew {
                DeleteSection(title: vm.deleteTitle, action: { vm.requestDelete() })
            }
        }
        .inputForm(
            focus: $focus,
            titles: vm.titles,
            canSave: vm.canSave,
            hasChanges: vm.hasChanges,
            currency: $vm.goal.currencyCode,
            save: { vm.save() }
        ) {
            dismiss()
        }
    }
    
    private var main: some View {
        Section {
            FormTextField(title: vm.titles.name, field: .name, text: $vm.goal.name, focus: $focus)
            icon
        } footer: {
            FormHint(text: vm.hints.name)
        }
        .listRowBackground(Color.zazuna.groupBackground)
    }
    
    private var icon: some View {
        FormField(title: vm.titles.icon) {
            IconChoiceGrid(icons: GoalIcon.allCases, title: { $0.title }, selection: $vm.goal.icon) { icon, size in
                TintedIcon(image: Image.system.goal(icon), color: vm.color, size: size)
            }
        }
    }
    
    private var deadline: some View {
        Section {
            OptionalDateRows(
                title: vm.deadlineTitle,
                dateTitle: vm.deadlineDateTitle,
                summary: vm.deadlineSummary,
                range: vm.earliestDeadline...,
                isOn: $vm.hasDeadline,
                date: $vm.deadline
            )
        } footer: {
            FormHint(text: vm.hints.date)
        }
        .listRowBackground(Color.zazuna.groupBackground)
    }
}
