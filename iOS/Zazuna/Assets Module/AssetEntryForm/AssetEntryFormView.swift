//
//  AssetEntryFormView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct AssetEntryFormView: View {
    @Environment(\.dismiss) private var dismiss
    
    @State private var vm: AssetEntryFormViewModel
    
    @FocusState private var focus: InputField?
    
    init(entry: AssetEntry, original: AssetEntry? = nil, marks: Set<AIField> = []) {
        _vm = State(initialValue: AssetEntryFormViewModel(entry: entry, original: original, marks: marks))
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
extension AssetEntryFormView {
    private var content: some View {
        Form {
            AmountHero(titles: vm.titles, isIncome: vm.isIncome, hint: vm.hints.amount, amount: $vm.amount, currency: $vm.entry.currencyCode, focus: $focus) {
                kind
            }
            
            category
            DateSection(title: vm.titles.date, latest: vm.today, hint: vm.hints.date, date: $vm.entry.day)
            NoteSection(title: vm.titles.note, text: $vm.entry.note, focus: $focus)
            
            if !vm.isNew {
                DeleteSection(title: vm.deleteTitle, action: { vm.requestDelete() })
            }
        }
        .inputForm(
            focus: $focus,
            titles: vm.titles,
            canSave: vm.canSave,
            hasChanges: vm.hasChanges,
            currency: $vm.entry.currencyCode,
            save: { vm.save() }
        ) {
            dismiss()
        }
    }
    
    private var kind: some View {
        SegmentedPicker(title: vm.kindTitle, values: AssetEntryKind.allCases, selection: $vm.kind, label: { vm.kindLabel($0) })
            .accessibilityLabel(vm.kindTitle)
            .padding(.horizontal, -Metrics.listMargin)
    }
    
    private var category: some View {
        ChipsSection(title: vm.titles.category, hint: vm.hints.category, isPlain: true) {
            ChoiceChips(
                items: vm.categories,
                edge: .list,
                fill: Color.zazuna.groupBackground,
                title: { vm.title(of: $0) },
                image: { Image.system.entry($0) },
                isSelected: { vm.isSelected($0) },
                select: { vm.select($0) }
            ) {}
        }
    }
}
