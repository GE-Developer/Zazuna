//
//  ResetCodeView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct ResetCodeView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @FocusState private var focus: AuthFieldKind?
    @State private var vm: ResetCodeViewModel
    @State private var submitTask: Task<Void, Never>?
    
    init(email: String, router: AuthRouter) {
        _vm = State(initialValue: ResetCodeViewModel(email: email, router: router))
    }
    
    var body: some View {
        content
            .onDisappear { submitTask?.cancel() }
            .onAppear { vm.start() }
            .onChange(of: vm.code.isComplete) { _, isComplete in
                if isComplete, focus == .code {
                    focus = .newPassword
                }
            }
            .keyboardDone(vm.titles.done, isActive: focus != nil) { focus = nil }
    }
}

// MARK: - Builder
extension ResetCodeView {
    private var content: some View {
        AuthScreen(isLoading: vm.isLoading, isEditing: focus != nil) {
            AuthHeader(title: vm.title, message: vm.message, detail: vm.email) {
                TintedSymbol(image: Image.system.resetPassword)
                    .symbolEffect(.bounce, value: reduceMotion ? 0 : vm.code.sentCount)
            }
        } content: {
            VStack(spacing: Metrics.spaceL) {
                AuthCodeSection(code: vm.code, focus: $focus, canResend: vm.canResend, resend: { await vm.resend() })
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
        } footer: {
            AuthFooter(error: vm.formError) {
                if vm.isPasswordChanged {
                    AuthButton(title: vm.signInTitle) {
                        vm.showSignIn()
                    }
                } else {
                    AuthButton(title: vm.submitTitle, isLoading: vm.isLoading) {
                        submit()
                    }
                    .disabled(!vm.canSubmit)
                }
            }
        }
    }
}

// MARK: - Logic
extension ResetCodeView {
    private func submit() {
        focus = nil
        guard submitTask == nil else { return }
        submitTask = Task {
            await vm.submit()
            submitTask = nil
        }
    }
}
