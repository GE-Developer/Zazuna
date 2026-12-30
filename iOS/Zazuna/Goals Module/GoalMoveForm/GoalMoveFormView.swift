//
//  GoalMoveFormView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct GoalMoveFormView: View {
    @Environment(\.dismiss) private var dismiss
    
    @State private var vm: GoalMoveFormViewModel
    
    @FocusState private var focus: InputField?
    
    init(move: GoalMove, original: GoalMove? = nil, marks: Set<AIField> = []) {
        _vm = State(initialValue: GoalMoveFormViewModel(move: move, original: original, marks: marks))
    }
    
    var body: some View {
        content
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { FormPrincipal(title: vm.title, subtitle: vm.subtitle) }
            .actionAlerts(vm.actions)
            .closeWhenDeleted(vm.isDeleted)
    }
}

// MARK: - Builder
extension GoalMoveFormView {
    private var content: some View {
        Form {
            AmountHero(titles: vm.titles, isIncome: vm.isDeposit, hint: vm.hint, amount: $vm.amount, currency: $vm.move.currencyCode, focus: $focus) {
                kind
            }
            
            PreviewSection {
                GoalRow(item: vm.previewItem)
            }
            
            DateSection(title: vm.titles.date, latest: vm.today, hint: vm.hints.date, date: $vm.move.day)
            NoteSection(title: vm.titles.note, text: $vm.move.note, focus: $focus)
            
            if !vm.isNew {
                DeleteSection(title: vm.deleteTitle, action: { vm.requestDelete() })
            }
        }
        .inputForm(
            focus: $focus,
            titles: vm.titles,
            canSave: vm.canSave,
            hasChanges: vm.hasChanges,
            currency: $vm.move.currencyCode,
            save: { vm.save() }
        ) {
            dismiss()
        }
    }
    
    private var kind: some View {
        SegmentedPicker(title: vm.kindTitle, values: GoalMoveKind.allCases, selection: $vm.kind, label: { vm.kindLabel($0) })
            .accessibilityLabel(vm.kindTitle)
            .padding(.horizontal, -Metrics.listMargin)
    }
}
