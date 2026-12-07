//
//  ResetPasswordView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct ResetPasswordView: View {
    @FocusState private var focus: AuthFieldKind?
    @State private var vm: ResetPasswordViewModel
    @State private var submitTask: Task<Void, Never>?
    
    init(email: String, router: AuthRouter) {
        _vm = State(initialValue: ResetPasswordViewModel(email: email, router: router))
    }
    
    var body: some View {
        content
            .onDisappear { submitTask?.cancel() }
            .keyboardDone(vm.doneTitle, isActive: focus != nil) { focus = nil }
    }
}

// MARK: - Builder
extension ResetPasswordView {
    private var content: some View {
        AuthScreen(isLoading: vm.isLoading, isEditing: focus != nil) {
            AuthHeader(title: vm.title, message: vm.message) {
                TintedSymbol(image: Image.system.resetPassword, size: Metrics.heroSymbolSlot)
            }
        } content: {
            AuthField(
                text: $vm.email,
                focus: $focus,
                kind: .email,
                title: vm.emailTitle,
                prompt: vm.emailPrompt,
                error: vm.emailError
            )
            .submitLabel(.go)
            .onSubmit { submit() }
        } footer: {
            VStack(spacing: Metrics.spaceM) {
                if let formError = vm.formError {
                    FieldMessage(text: formError, isError: true, alignment: .center)
                }
                AuthButton(title: vm.submitTitle, isLoading: vm.isLoading) {
                    submit()
                }
                .disabled(!vm.canSubmit)
            }
        }
    }
}

// MARK: - Logic
extension ResetPasswordView {
    private func submit() {
        focus = nil
        guard submitTask == nil else { return }
        submitTask = Task {
            await vm.submit()
            submitTask = nil
        }
    }
}
