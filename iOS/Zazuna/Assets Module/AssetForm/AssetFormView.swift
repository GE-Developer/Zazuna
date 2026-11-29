//
//  AssetFormView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct AssetFormView: View {
    @Environment(\.dismiss) private var dismiss
    
    @State private var vm: AssetFormViewModel
    
    @FocusState private var focus: InputField?
    
    init(asset: Asset) {
        _vm = State(initialValue: AssetFormViewModel(asset: asset))
    }
    
    var body: some View {
        content
            .navigationTitle(vm.title)
            .navigationBarTitleDisplayMode(.inline)
            .assetAlerts(vm.actions)
            .paywall($vm.paywall)
            .onChange(of: vm.asset.icon) { vm.selectionChanged() }
            .closeWhenDeleted(vm.isDeleted)
    }
}

// MARK: - Builder
extension AssetFormView {
    private var content: some View {
        Form {
            PreviewSection {
                AssetRow(item: vm.previewItem, placeholder: vm.titles.name, placeholderLabel: vm.unnamedTitle)
            }
            
            main
            
            AmountSection(
                titles: vm.titles,
                title: vm.amountTitle,
                hint: vm.amountHint,
                amount: $vm.amount,
                currency: $vm.asset.currencyCode,
                focus: $focus
            )
            
            NoteSection(title: vm.titles.note, text: $vm.asset.note, focus: $focus) {}
            
            if !vm.isNew {
                DeleteSection(title: vm.deleteTitle, action: vm.requestDelete)
            }
        }
        .inputForm(focus: $focus, titles: vm.titles, canSave: vm.canSave, hasChanges: vm.hasChanges, save: vm.save) { dismiss() }
    }
    
    private var main: some View {
        Section {
            FormTextField(title: vm.titles.name, field: .name, text: $vm.asset.name, focus: $focus)
            FormPicker(title: vm.titles.category, values: AssetCategory.allCases, selection: $vm.category, label: \.title)
            icon
        } footer: {
            FormHint(text: vm.nameHint)
        }
        .listRowBackground(Color.zazuna.groupBackground)
    }
    
    private var icon: some View {
        FormField(title: vm.iconTitle) {
            IconChoiceGrid(icons: vm.iconChoices, title: \.title, selection: $vm.asset.icon) { icon, size in
                AssetIconView(icon: icon, color: .asset(vm.asset.category), size: size)
            }
        }
    }
}
