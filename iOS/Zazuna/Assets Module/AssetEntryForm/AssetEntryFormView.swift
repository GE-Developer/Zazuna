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
    
    init(entry: AssetEntry) {
        _vm = State(initialValue: AssetEntryFormViewModel(entry: entry))
    }
    
    var body: some View {
        content
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
            .entryAlerts(vm.actions)
            .closeWhenDeleted(vm.isDeleted)
    }
}

// MARK: - Builder
extension AssetEntryFormView {
    private var content: some View {
        Form {
            PreviewSection {
                LedgerRow(item: vm.previewItem)
            }
            
            kind
            AmountSection(titles: vm.titles, isIncome: vm.isIncome, amount: $vm.amount, currency: $vm.entry.currencyCode, focus: $focus)
            category
            date
            NoteSection(title: vm.titles.note, text: $vm.entry.note, focus: $focus) {}
            
            if !vm.isNew {
                DeleteSection(title: vm.deleteTitle, action: vm.requestDelete)
            }
        }
        .inputForm(focus: $focus, titles: vm.titles, canSave: vm.canSave, hasChanges: vm.hasChanges, save: vm.save) { dismiss() }
    }
    
    private var kind: some View {
        Section {
            SegmentedPicker(title: vm.kindTitle, values: AssetEntryKind.allCases, selection: $vm.kind, label: vm.kindLabel)
                .accessibilityLabel(vm.kindTitle)
        }
        .listRowInsets(EdgeInsets())
        .listRowBackground(Color.zazuna.clear)
    }
    
    private var category: some View {
        ChipsSection(title: vm.titles.category) {
            ChoiceChips(
                items: vm.categories,
                title: vm.title(of:),
                image: { Image.system.entry($0) },
                isSelected: vm.isSelected,
                select: vm.select
            ) {}
        }
    }
    
    private var date: some View {
        Section {
            DatePicker(vm.titles.date, selection: $vm.entry.day, in: ...vm.today, displayedComponents: .date)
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
