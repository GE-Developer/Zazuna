//
//  AccountDeletionView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import AuthenticationServices
import StoreKit
import SwiftUI

struct AccountDeletionView: View {
    @FocusState private var focus: AuthFieldKind?
    @State private var vm = AccountDeletionViewModel()
    
    var body: some View {
        content
            .navigationTitle(vm.title)
            .navigationBarTitleDisplayMode(.inline)
            .manageSubscriptionsSheet(isPresented: $vm.isShowingSubscriptions)
            .alert(vm.confirmTitle, isPresented: $vm.isConfirming) {
                Button(vm.deleteTitle, role: .destructive) {
                    delete()
                }
                Button(vm.cancelTitle, role: .cancel) {}
            } message: {
                Text(vm.confirmMessage)
            }
            .errorAlert(vm.errorTitle, okTitle: vm.okTitle, message: $vm.errorMessage)
            .keyboardDone(vm.doneTitle, isActive: focus != nil) { focus = nil }
            .navigationBarBackButtonHidden(vm.isDeleting)
            .interactiveDismissDisabled(vm.isDeleting)
    }
}

// MARK: - Builder
extension AccountDeletionView {
    private var content: some View {
        List {
            Section {
                ForEach(vm.items) { item in
                    SettingsRow(title: item.title, image: Image.system.deletionItem(item.id))
                }
            } header: {
                Text(vm.message)
                    .font(.subheadline)
                    .foregroundStyle(Color.zazuna.mainText)
                    .textCase(nil)
            }
            .listRowBackground(Color.zazuna.groupBackground)
            
            Section {
                Button {
                    vm.isShowingSubscriptions = true
                } label: {
                    SettingsRow(title: vm.manageSubscriptionsTitle, image: Image.system.manage)
                }
            } footer: {
                FormHint(text: vm.subscriptionTitle)
            }
            .listRowBackground(Color.zazuna.groupBackground)
            
            if vm.isAppleAccount {
                Section {
                    AppleSignInButton(title: vm.appleTitle, isLoading: vm.isDeleting) { request in
                        vm.prepareApple(request)
                    } onCompletion: { result in
                        vm.receiveApple(result)
                    }
                    .listRowBackground(Color.zazuna.clear)
                    .listRowInsets(EdgeInsets())
                } footer: {
                    FormHint(text: vm.appleFooter)
                }
            } else {
                Section {
                    AuthField(
                        text: $vm.password,
                        focus: $focus,
                        kind: .password,
                        title: vm.passwordTitle,
                        hint: vm.confirmFooter,
                        error: vm.passwordError,
                        revealTitle: vm.revealTitle
                    )
                    .submitLabel(.done)
                    .onSubmit { vm.confirmPassword() }
                }
                .listRowBackground(Color.zazuna.clear)
                .listRowInsets(EdgeInsets())
                
                Section {
                    Button(vm.deleteTitle, role: .destructive) {
                        vm.confirmPassword()
                    }
                    .foregroundStyle(vm.canDelete ? Color.zazuna.destructive : Color.zazuna.secondaryText)
                    .frame(maxWidth: .infinity)
                    .overlay(alignment: .trailing) {
                        if vm.isDeleting {
                            ProgressView()
                        }
                    }
                    .disabled(!vm.canDelete)
                }
                .listRowBackground(Color.zazuna.groupBackground)
            }
        }
        .listScreenStyle()
    }
}

// MARK: - Logic
extension AccountDeletionView {
    private func delete() {
        Task {
            await vm.delete()
        }
    }
}
