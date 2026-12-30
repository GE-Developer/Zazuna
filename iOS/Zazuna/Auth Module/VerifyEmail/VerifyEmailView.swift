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
            .onChange(of: vm.code.isComplete) { _, isComplete in
                if isComplete {
                    submit()
                }
            }
            .keyboardDone(vm.titles.done, isActive: focus != nil) { focus = nil }
    }
}

// MARK: - Builder
extension VerifyEmailView {
    private var content: some View {
        AuthScreen(isLoading: vm.isLoading, isEditing: focus != nil) {
            AuthHeader(title: vm.title, message: vm.message, detail: vm.email) {
                TintedSymbol(image: Image.system.mail)
                    .symbolEffect(.bounce, value: reduceMotion ? 0 : vm.code.sentCount)
            }
        } content: {
            AuthCodeSection(code: vm.code, focus: $focus, canResend: vm.canResend, resend: { await vm.resend() })
        } footer: {
            AuthFooter(error: vm.formError) {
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
}
