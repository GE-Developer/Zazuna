//
//  ChangePasswordView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct ChangePasswordView: View {
    @Environment(\.dismiss) private var dismiss
    @FocusState private var focus: AuthFieldKind?
    @State private var vm = ChangePasswordViewModel()
    
    var body: some View {
        content
            .keyboardDone(vm.doneTitle, isActive: focus != nil) { focus = nil }
            .alert(vm.changedTitle, isPresented: $vm.isChanged) {
                Button(vm.okTitle) {
                    dismiss()
                }
            } message: {
                Text(vm.changedMessage)
            }
    }
}

// MARK: - Builder
extension ChangePasswordView {
    private var content: some View {
        AuthScreen(isLoading: vm.isLoading, isEditing: focus != nil) {
            AuthHeader(title: vm.title, message: vm.message) {
                TintedSymbol(image: Image.system.password, size: Metrics.heroSymbolSlot)
            }
        } content: {
            VStack(spacing: Metrics.spaceL) {
                AuthField(
                    text: $vm.currentPassword,
                    focus: $focus,
                    kind: .password,
                    title: vm.currentTitle,
                    error: vm.currentError,
                    revealTitle: vm.revealTitle
                )
                .submitLabel(.next)
                .onSubmit { focus = .newPassword }
                
                AuthField(
                    text: $vm.newPassword,
                    focus: $focus,
                    kind: .newPassword,
                    title: vm.newTitle,
                    hint: vm.passwordHint,
                    error: vm.newError,
                    revealTitle: vm.revealTitle
                )
                .submitLabel(.go)
                .onSubmit { submit() }
            }
        } footer: {
            VStack(spacing: Metrics.spaceM) {
                if let formError = vm.formError {
                    FieldMessage(text: formError, isError: true, alignment: .center)
                }
                AuthButton(title: vm.saveTitle, isLoading: vm.isLoading) {
                    submit()
                }
                .disabled(!vm.canSubmit)
            }
        }
    }
}

// MARK: - Logic
extension ChangePasswordView {
    private func submit() {
        focus = nil
        Task {
            await vm.submit()
        }
    }
}
