//
//  SetPasswordView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct SetPasswordView: View {
    @FocusState private var focus: AuthFieldKind?
    @State private var vm = SetPasswordViewModel()
    
    var body: some View {
        NavigationStack {
            content
                .toolbar { toolbarItems }
                .keyboardDone(vm.doneTitle, isActive: focus != nil) { focus = nil }
        }
    }
}

// MARK: - Builder
extension SetPasswordView {
    private var content: some View {
        AuthScreen(isLoading: vm.isLoading, isEditing: focus != nil) {
            AuthHeader(title: vm.title, message: vm.message, detail: vm.email) {
                TintedSymbol(image: Image.system.password, size: Metrics.heroSymbolSlot)
            }
        } content: {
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
    
    @ToolbarContentBuilder
    private var toolbarItems: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            Button(vm.signOutTitle) {
                signOut()
            }
            .disabled(vm.isLoading)
        }
    }
}

// MARK: - Logic
extension SetPasswordView {
    private func signOut() {
        focus = nil
        Task {
            await vm.signOut()
        }
    }
    
    private func submit() {
        focus = nil
        Task {
            await vm.submit()
        }
    }
}
