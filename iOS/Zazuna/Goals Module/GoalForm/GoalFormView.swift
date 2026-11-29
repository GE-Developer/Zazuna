//
//  GoalFormView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct GoalFormView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    
    @State private var vm: GoalFormViewModel
    
    @FocusState private var focus: InputField?
    
    init(goal: Goal) {
        _vm = State(initialValue: GoalFormViewModel(goal: goal))
    }
    
    var body: some View {
        content
            .navigationTitle(vm.title)
            .navigationBarTitleDisplayMode(.inline)
            .goalAlerts(vm.actions)
            .paywall($vm.paywall)
            .onChange(of: vm.goal.icon) { vm.selectionChanged() }
            .closeWhenDeleted(vm.isDeleted)
    }
}

// MARK: - Builder
extension GoalFormView {
    private var content: some View {
        Form {
            PreviewSection {
                GoalRow(item: vm.previewItem, placeholder: vm.titles.name, placeholderLabel: vm.unnamedTitle)
            }
            
            main
            
            AmountSection(
                titles: vm.titles,
                title: vm.targetTitle,
                hint: vm.targetHint,
                amount: $vm.target,
                currency: $vm.goal.currencyCode,
                focus: $focus
            )
            
            deadline
            
            if vm.isNew {
                AmountSection(
                    titles: vm.titles,
                    title: vm.initialTitle,
                    isIncome: true,
                    isCurrencyShown: false,
                    hint: vm.initialHint,
                    field: .saved,
                    amount: $vm.initial,
                    currency: $vm.goal.currencyCode,
                    focus: $focus
                )
            }
            
            NoteSection(title: vm.titles.note, text: $vm.goal.note, focus: $focus) {}
            
            if !vm.isNew {
                DeleteSection(title: vm.deleteTitle, action: vm.requestDelete)
            }
        }
        .inputForm(focus: $focus, titles: vm.titles, canSave: vm.canSave, hasChanges: vm.hasChanges, save: vm.save) { dismiss() }
    }
    
    private var main: some View {
        Section {
            FormTextField(title: vm.titles.name, field: .name, text: $vm.goal.name, focus: $focus)
            icon
        } footer: {
            FormHint(text: vm.nameHint)
        }
        .listRowBackground(Color.zazuna.groupBackground)
    }
    
    private var icon: some View {
        FormField(title: vm.iconTitle) {
            IconChoiceGrid(icons: GoalIcon.allCases, title: \.title, selection: $vm.goal.icon) { icon, size in
                TintedIcon(image: Image.system.goal(icon), color: vm.color, size: size)
            }
        }
    }
    
    private var deadline: some View {
        Section {
            Toggle(vm.deadlineTitle, isOn: $vm.hasDeadline.animation(.zazuna(reduceMotion: reduceMotion)))
                .rowHeight(.field)
            
            if vm.hasDeadline {
                DatePicker(selection: $vm.deadline, in: vm.earliestDeadline..., displayedComponents: .date) {
                    deadlineLabel
                }
                .rowHeight(.field)
            }
        }
        .listRowBackground(Color.zazuna.groupBackground)
    }
    
    private var deadlineLabel: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(vm.deadlineDateTitle)
            
            if let summary = vm.deadlineSummary {
                Text(summary)
                    .font(.footnote)
                    .foregroundStyle(Color.zazuna.secondaryText)
                    .contentTransition(.numericText())
            }
        }
    }
}
