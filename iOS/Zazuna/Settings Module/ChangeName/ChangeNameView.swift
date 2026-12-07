//
//  ChangeNameView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct ChangeNameView: View {
    @Environment(\.dismiss) private var dismiss
    @FocusState private var focus: AuthFieldKind?
    @State private var vm = ChangeNameViewModel()
    
    var body: some View {
        content
            .keyboardDone(vm.doneTitle, isActive: focus != nil) { focus = nil }
    }
}

// MARK: - Builder
extension ChangeNameView {
    private var content: some View {
        AuthScreen(isLoading: false, isEditing: focus != nil) {
            AuthHeader(title: vm.title) {
                TintedSymbol(image: Image.system.field(.name), size: Metrics.heroSymbolSlot)
            }
        } content: {
            AuthField(
                text: $vm.name,
                focus: $focus,
                kind: .name,
                title: vm.nameTitle,
                prompt: vm.namePrompt
            )
            .submitLabel(.done)
            .onSubmit { save() }
        } footer: {
            AuthButton(title: vm.saveTitle, isLoading: false) {
                save()
            }
            .disabled(!vm.canSubmit)
        }
    }
}

// MARK: - Logic
extension ChangeNameView {
    private func save() {
        focus = nil
        guard vm.save() else { return }
        dismiss()
    }
}
