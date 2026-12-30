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
    
    init(asset: Asset, marks: Set<AIField> = []) {
        _vm = State(initialValue: AssetFormViewModel(asset: asset, marks: marks))
    }
    
    var body: some View {
        content
            .navigationTitle(vm.title)
            .navigationBarTitleDisplayMode(.inline)
            .actionAlerts(vm.actions)
            .paywall($vm.paywall)
            .onChange(of: vm.asset.icon) { vm.selectionChanged() }
            .closeWhenDeleted(vm.isDeleted)
    }
}

// MARK: - Builder
extension AssetFormView {
    private var content: some View {
        Form {
            AmountHero(
                titles: vm.titles,
                title: vm.amountTitle,
                hint: vm.hints.amount,
                amount: $vm.amount,
                currency: $vm.asset.currencyCode,
                focus: $focus
            )
            
            main
            NoteSection(title: vm.titles.note, text: $vm.asset.note, focus: $focus)
            
            if !vm.isNew {
                DeleteSection(title: vm.deleteTitle, action: { vm.requestDelete() })
            }
        }
        .inputForm(
            focus: $focus,
            titles: vm.titles,
            canSave: vm.canSave,
            hasChanges: vm.hasChanges,
            currency: $vm.asset.currencyCode,
            save: { vm.save() }
        ) {
            dismiss()
        }
    }
    
    private var main: some View {
        Section {
            FormTextField(title: vm.titles.name, field: .name, text: $vm.asset.name, focus: $focus)
            FormPicker(title: vm.titles.category, values: AssetCategory.allCases, selection: $vm.category, label: { $0.title })
            icon
        } footer: {
            FormHint(text: vm.mainHint)
        }
        .listRowBackground(Color.zazuna.groupBackground)
    }
    
    private var icon: some View {
        FormField(title: vm.titles.icon) {
            IconChoiceGrid(icons: vm.iconChoices, title: { $0.title }, selection: $vm.asset.icon) { icon, size in
                TintedIcon(image: Image.system.asset(icon), color: .asset(vm.asset.category), size: size)
            }
        }
    }
}
