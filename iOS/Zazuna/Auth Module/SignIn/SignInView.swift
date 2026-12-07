//
//  SignInView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct SignInView: View {
    @FocusState private var focus: AuthFieldKind?
    @State private var vm: SignInViewModel
    @State private var submitTask: Task<Void, Never>?
    
    init(email: String, router: AuthRouter) {
        _vm = State(initialValue: SignInViewModel(email: email, router: router))
    }
    
    var body: some View {
        content
            .onDisappear { submitTask?.cancel() }
            .keyboardDone(vm.doneTitle, isActive: focus != nil) { focus = nil }
            .errorAlert(vm.errorTitle, okTitle: vm.okTitle, message: $vm.errorMessage)
    }
}

// MARK: - Builder
extension SignInView {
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
                text: $vm.email,
                focus: $focus,
                kind: .email,
                title: vm.emailTitle,
                prompt: vm.emailPrompt,
                error: vm.emailError
            )
            .submitLabel(.next)
            .onSubmit { focus = .password }
            
            VStack(alignment: .trailing, spacing: 0) {
                AuthField(
                    text: $vm.password,
                    focus: $focus,
                    kind: .password,
                    title: vm.passwordTitle,
                    error: vm.passwordError,
                    revealTitle: vm.revealTitle
                )
                .submitLabel(.go)
                .onSubmit { submit() }
                
                Button(vm.forgotTitle) {
                    forgotPassword()
                }
                .linkButtonStyle(isSubtle: true)
                .padding(.trailing, Metrics.spaceXS)
            }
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
extension SignInView {
    private func submit() {
        focus = nil
        guard submitTask == nil else { return }
        submitTask = Task {
            await vm.submit()
            submitTask = nil
        }
    }
    
    private func forgotPassword() {
        focus = nil
        vm.forgotPassword()
    }
}
