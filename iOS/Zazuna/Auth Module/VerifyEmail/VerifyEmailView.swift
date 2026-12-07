//
//  VerifyEmailView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct VerifyEmailView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @FocusState private var focus: AuthFieldKind?
    @State private var vm: VerifyEmailViewModel
    @State private var submitTask: Task<Void, Never>?
    
    init(email: String, isCodeSent: Bool, router: AuthRouter) {
        _vm = State(initialValue: VerifyEmailViewModel(email: email, isCodeSent: isCodeSent, router: router))
    }
    
    var body: some View {
        content
            .onDisappear { submitTask?.cancel() }
            .onAppear { vm.start() }
            .task { await focusCode() }
            .onChange(of: vm.isCodeComplete) { _, isComplete in
                if isComplete {
                    submit()
                }
            }
            .onChange(of: vm.codeError) { _, error in
                if error != nil, vm.code.isEmpty {
                    focus = .code
                }
            }
            .keyboardDone(vm.doneTitle, isActive: focus != nil) { focus = nil }
    }
}

// MARK: - Builder
extension VerifyEmailView {
    private var content: some View {
        AuthScreen(isLoading: vm.isLoading, isEditing: focus != nil) {
            AuthHeader(title: vm.title, message: vm.message, detail: vm.email) {
                TintedSymbol(image: Image.system.mail, size: Metrics.heroSymbolSlot)
                    .symbolEffect(.bounce, value: reduceMotion ? 0 : vm.sentCount)
            }
        } content: {
            VStack(spacing: Metrics.spaceL) {
                AuthCodeField(
                    code: $vm.code,
                    focus: $focus,
                    title: vm.codeTitle,
                    hint: vm.codeHint,
                    error: vm.codeError
                )
                Button(vm.resendTitle) {
                    resend()
                }
                .linkButtonStyle()
                .monospacedDigit()
                .disabled(!vm.canResend)
            }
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
extension VerifyEmailView {
    private func submit() {
        focus = nil
        guard submitTask == nil else { return }
        submitTask = Task {
            await vm.submit()
            submitTask = nil
        }
    }
    
    private func resend() {
        Task {
            await vm.resend()
        }
    }
    
    private func focusCode() async {
        try? await Task.sleep(for: Metrics.focusDelay)
        focus = .code
    }
}
