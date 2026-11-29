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
    
    init(move: GoalMove) {
        _vm = State(initialValue: GoalMoveFormViewModel(move: move))
    }
    
    var body: some View {
        content
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
            .goalMoveAlerts(vm.actions)
            .closeWhenDeleted(vm.isDeleted)
    }
}

// MARK: - Builder
extension GoalMoveFormView {
    private var content: some View {
        Form {
            PreviewSection {
                GoalRow(item: vm.previewItem)
            }
            
            kind
            AmountSection(titles: vm.titles, isIncome: vm.isDeposit, hint: vm.hint, amount: $vm.amount, currency: $vm.move.currencyCode, focus: $focus)
            date
            NoteSection(title: vm.titles.note, text: $vm.move.note, focus: $focus) {}
            
            if !vm.isNew {
                DeleteSection(title: vm.deleteTitle, action: vm.requestDelete)
            }
        }
        .inputForm(focus: $focus, titles: vm.titles, canSave: vm.canSave, hasChanges: vm.hasChanges, save: vm.save) { dismiss() }
    }
    
    private var kind: some View {
        Section {
            SegmentedPicker(title: vm.kindTitle, values: GoalMoveKind.allCases, selection: $vm.kind, label: vm.kindLabel)
                .accessibilityLabel(vm.kindTitle)
        }
        .listRowInsets(EdgeInsets())
        .listRowBackground(Color.zazuna.clear)
    }
    
    private var date: some View {
        Section {
            DatePicker(vm.titles.date, selection: $vm.move.day, in: ...vm.today, displayedComponents: .date)
                .rowHeight(.field)
        }
        .listRowBackground(Color.zazuna.groupBackground)
    }
    
    private var principal: some View {
        VStack(spacing: 0) {
            Text(vm.title)
                .font(.headline)
                .foregroundStyle(Color.zazuna.mainText)
            Text(vm.subtitle)
                .font(.caption)
                .foregroundStyle(Color.zazuna.secondaryText)
        }
        .fitsOneLine()
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
    
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .principal) {
            principal
        }
    }
}
