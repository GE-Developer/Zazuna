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
            .keyboardDone(vm.titles.done, isActive: focus != nil) { focus = nil }
            .alert(vm.changedTitle, isPresented: $vm.isChanged) {
                Button(vm.titles.ok) {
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
                TintedSymbol(image: Image.system.password)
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
            AuthFooter(error: vm.formError) {
                AuthButton(title: vm.titles.save, isLoading: vm.isLoading) {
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
