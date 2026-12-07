//
//  SignUpView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct SignUpView: View {
    @FocusState private var focus: AuthFieldKind?
    @State private var vm: SignUpViewModel
    @State private var submitTask: Task<Void, Never>?
    
    init(router: AuthRouter) {
        _vm = State(initialValue: SignUpViewModel(router: router))
    }
    
    var body: some View {
        content
            .onDisappear { submitTask?.cancel() }
            .keyboardDone(vm.doneTitle, isActive: focus != nil) { focus = nil }
    }
}

// MARK: - Builder
extension SignUpView {
    private var content: some View {
        AuthScreen(isLoading: vm.isLoading, isEditing: focus != nil) {
            AuthHeader(title: vm.title, message: vm.message)
        } content: {
            fields
        } footer: {
            footer
        }
    }
    
    private var fields: some View {
        VStack(spacing: Metrics.spaceL) {
            AuthField(
                text: $vm.name,
                focus: $focus,
                kind: .name,
                title: vm.nameTitle,
                prompt: vm.namePrompt
            )
            .submitLabel(.next)
            .onSubmit { focus = .email }
            
            AuthField(
                text: $vm.email,
                focus: $focus,
                kind: .email,
                title: vm.emailTitle,
                prompt: vm.emailPrompt,
                error: vm.emailError
            )
            .submitLabel(.next)
            .onSubmit { focus = .newPassword }
            
            AuthField(
                text: $vm.password,
                focus: $focus,
                kind: .newPassword,
                title: vm.passwordTitle,
                hint: vm.passwordHint,
                error: vm.passwordError,
                revealTitle: vm.revealTitle
            )
            .submitLabel(.go)
            .onSubmit { submit() }
        }
    }
    
    private var footer: some View {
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

// MARK: - Logic
extension SignUpView {
    private func submit() {
        focus = nil
        guard submitTask == nil else { return }
        submitTask = Task {
            await vm.submit()
            submitTask = nil
        }
    }
}
