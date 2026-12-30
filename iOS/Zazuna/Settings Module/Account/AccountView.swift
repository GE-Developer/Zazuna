//
//  AccountView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import AuthenticationServices
import SwiftUI

struct AccountView: View {
    @State private var vm = AccountViewModel()
    
    var body: some View {
        content
            .navigationTitle(vm.title)
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(isPresented: $vm.isShowingDeletion) {
                NavigationLazyView(AccountDeletionView())
            }
            .confirmAlert(
                vm.signOutConfirmTitle,
                isPresented: $vm.isConfirmingSignOut,
                actionTitle: vm.signOutTitle,
                cancelTitle: vm.titles.cancel
            ) {
                signOut()
            }
            .confirmAlert(
                vm.unlinkConfirmTitle,
                isPresented: $vm.isConfirmingUnlink,
                actionTitle: vm.unlinkAppleTitle,
                cancelTitle: vm.titles.cancel,
                message: vm.unlinkConfirmMessage
            ) {
                unlinkApple()
            }
            .confirmAlert(
                vm.wipeConfirmTitle,
                isPresented: $vm.isConfirmingWipe,
                actionTitle: vm.titles.delete,
                cancelTitle: vm.titles.cancel,
                message: vm.wipeConfirmMessage
            ) {
                wipe()
            }
            .confirmAlert(
                vm.unsyncedTitle,
                isPresented: $vm.isConfirmingUnsynced,
                actionTitle: vm.signOutAnywayTitle,
                cancelTitle: vm.titles.cancel,
                message: vm.unsyncedMessage
            ) {
                forceSignOut()
            }
            .errorAlert(vm.errorTitle, okTitle: vm.titles.ok, message: $vm.errorMessage)
    }
}

// MARK: - Builder
extension AccountView {
    private var content: some View {
        List {
            profileSection
            signInSection
            signOutSection
            wipeSection
            deleteSection
        }
        .navigationBarBackButtonHidden(vm.isWiping)
        .interactiveDismissDisabled(vm.isWiping)
        .listScreenStyle()
    }
    
    private var profileSection: some View {
        Section {
            nameRow
            SettingsRow(title: vm.emailTitle, image: Image.system.mail, value: vm.email, valueTruncation: .middle)
            SettingsRow(title: vm.syncTitle, image: Image.system.sync, value: vm.syncText)
        }
        .listRowBackground(Color.zazuna.groupBackground)
    }
    
    private var nameRow: some View {
        NavigationLink {
            NavigationLazyView(ChangeNameView())
        } label: {
            if let name = vm.name {
                SettingsRow(title: vm.nameFieldTitle, image: Image.system.field(.name), value: name)
            } else {
                SettingsRow(title: vm.nameTitle, image: Image.system.field(.name))
            }
        }
        .disabled(vm.isWiping)
    }
    
    private var signInSection: some View {
        Section {
            if vm.hasPassword {
                NavigationLink {
                    NavigationLazyView(ChangePasswordView())
                } label: {
                    SettingsRow(title: vm.changePasswordTitle, image: Image.system.password)
                }
                .disabled(vm.isWiping)
            }
            
            if vm.isAppleLinked {
                SettingsRow(title: vm.appleTitle, image: Image.system.apple, value: vm.appleLinkedTitle)
                unlinkRow
            } else {
                appleButton
            }
        } header: {
            SectionTitle(title: vm.signInMethodsTitle, isSecondary: true)
        } footer: {
            if !vm.isAppleLinked {
                FormHint(text: vm.appleLinkFooter)
            }
        }
        .listRowBackground(Color.zazuna.groupBackground)
    }
    
    @ViewBuilder
    private var unlinkRow: some View {
        if vm.canUnlinkApple {
            Button {
                vm.isConfirmingUnlink = true
            } label: {
                SettingsRow(title: vm.unlinkAppleTitle, image: Image.system.apple, isDestructive: true, isBusy: vm.isLinkingApple)
            }
            .disabled(vm.isLinkingApple || vm.isWiping)
        }
    }
    
    private var appleButton: some View {
        AppleSignInButton(title: vm.appleButtonTitle, isLoading: vm.isLinkingApple) { request in
            vm.prepareApple(request)
        } onCompletion: { result in
            linkApple(result)
        }
        .disabled(vm.isWiping)
        .listRowInsets(EdgeInsets(top: Metrics.spaceS, leading: Metrics.cardInset, bottom: Metrics.spaceS, trailing: Metrics.cardInset))
    }
    
    private var signOutSection: some View {
        Section {
            Button {
                vm.isConfirmingSignOut = true
            } label: {
                SettingsRow(title: vm.signOutTitle, image: Image.system.signOut, isBusy: vm.isSigningOut)
            }
            .disabled(vm.isSigningOut || vm.isWiping)
        }
        .listRowBackground(Color.zazuna.groupBackground)
    }
    
    private var wipeSection: some View {
        Section {
            Button {
                vm.requestWipe()
            } label: {
                SettingsRow(title: vm.wipeTitle, image: Image.system.trash, isDestructive: true, isBusy: vm.isWiping)
            }
            .disabled(vm.isSigningOut || vm.isWiping || vm.isLinkingApple)
        } footer: {
            FormHint(text: vm.wipeFooter)
        }
        .listRowBackground(Color.zazuna.groupBackground)
    }
    
    private var deleteSection: some View {
        Section {
            Button {
                vm.isShowingDeletion = true
            } label: {
                SettingsRow(title: vm.deleteTitle, image: Image.system.deleteAccount, isDestructive: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .disabled(vm.isSigningOut || vm.isWiping)
        }
        .listRowBackground(Color.zazuna.groupBackground)
    }
}

// MARK: - Logic
extension AccountView {
    private func signOut() {
        Task {
            await vm.signOut()
        }
    }
    
    private func forceSignOut() {
        Task {
            await vm.forceSignOut()
        }
    }
    
    private func wipe() {
        Task {
            guard await vm.wipe() else { return }
            AccessibilityNotification.Announcement(vm.wipeDoneAnnouncement).post()
        }
    }
    
    private func linkApple(_ result: Result<ASAuthorizationAppleIDCredential, any Error>) {
        Task {
            await vm.linkApple(result)
        }
    }
    
    private func unlinkApple() {
        Task {
            await vm.unlinkApple()
        }
    }
}
