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
            .alert(vm.signOutConfirmTitle, isPresented: $vm.isConfirmingSignOut) {
                Button(vm.signOutTitle, role: .destructive) {
                    signOut()
                }
                Button(vm.cancelTitle, role: .cancel) {}
            }
            .alert(vm.unlinkConfirmTitle, isPresented: $vm.isConfirmingUnlink) {
                Button(vm.unlinkAppleTitle, role: .destructive) {
                    unlinkApple()
                }
                Button(vm.cancelTitle, role: .cancel) {}
            } message: {
                Text(vm.unlinkConfirmMessage)
            }
            .alert(vm.wipeConfirmTitle, isPresented: $vm.isConfirmingWipe) {
                Button(vm.wipeActionTitle, role: .destructive) {
                    wipe()
                }
                Button(vm.cancelTitle, role: .cancel) {}
            } message: {
                Text(vm.wipeConfirmMessage)
            }
            .alert(vm.unsyncedTitle, isPresented: $vm.isConfirmingUnsynced) {
                Button(vm.signOutAnywayTitle, role: .destructive) {
                    forceSignOut()
                }
                Button(vm.cancelTitle, role: .cancel) {}
            } message: {
                Text(vm.unsyncedMessage)
            }
            .errorAlert(vm.errorTitle, okTitle: vm.okTitle, message: $vm.errorMessage)
    }
}

// MARK: - Builder
extension AccountView {
    private var content: some View {
        List {
            header
            nameSection
            syncSection
            signInMethods
            unlinkSection
            appleLink
            signOutSection
            wipeSection
            DeleteSection(title: vm.deleteTitle) {
                vm.isShowingDeletion = true
            }
            .disabled(vm.isSigningOut || vm.isWiping)
        }
        .navigationBarBackButtonHidden(vm.isWiping)
        .interactiveDismissDisabled(vm.isWiping)
        .listScreenStyle()
    }
    
    private var header: some View {
        Section {
            VStack(spacing: Metrics.spaceS) {
                Image.system.account
                    .font(.system(size: Metrics.heroSymbolSlot, weight: .light))
                    .foregroundStyle(Color.zazuna.accent)
                    .accessibilityHidden(true)
                
                if let name = vm.name {
                    Text(name)
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(Color.zazuna.mainText)
                }
                
                Text(vm.email)
                    .font(.subheadline)
                    .foregroundStyle(Color.zazuna.secondaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(Metrics.captionScale)
                    .truncationMode(.middle)
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .combine)
            .listRowBackground(Color.zazuna.clear)
        }
    }
    
    private var nameSection: some View {
        Section {
            NavigationLink {
                NavigationLazyView(ChangeNameView())
            } label: {
                SettingsRow(title: vm.nameTitle, image: Image.system.field(.name))
            }
            .disabled(vm.isWiping)
        }
        .listRowBackground(Color.zazuna.groupBackground)
    }
    
    private var syncSection: some View {
        Section {
            SettingsRow(title: vm.syncTitle, image: Image.system.sync, value: vm.syncText)
        }
        .listRowBackground(Color.zazuna.groupBackground)
    }
    
    private var signInMethods: some View {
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
            }
        } header: {
            SectionTitle(title: vm.signInMethodsTitle, isSecondary: true)
        }
        .listRowBackground(Color.zazuna.groupBackground)
    }
    
    @ViewBuilder
    private var unlinkSection: some View {
        if vm.canUnlinkApple {
            Section {
                Button(vm.unlinkAppleTitle, role: .destructive) {
                    vm.isConfirmingUnlink = true
                }
                .foregroundStyle(Color.zazuna.destructive)
                .frame(maxWidth: .infinity)
                .overlay(alignment: .trailing) {
                    if vm.isLinkingApple {
                        ProgressView()
                    }
                }
                .disabled(vm.isLinkingApple || vm.isWiping)
            }
            .listRowBackground(Color.zazuna.groupBackground)
        }
    }
    
    @ViewBuilder
    private var appleLink: some View {
        if !vm.isAppleLinked {
            Section {
                AppleSignInButton(title: vm.appleButtonTitle, isLoading: vm.isLinkingApple) { request in
                    vm.prepareApple(request)
                } onCompletion: { result in
                    linkApple(result)
                }
                .disabled(vm.isWiping)
                .listRowBackground(Color.zazuna.clear)
                .listRowInsets(EdgeInsets())
            } footer: {
                FormHint(text: vm.appleLinkFooter)
            }
        }
    }
    
    private var signOutSection: some View {
        Section {
            Button {
                vm.isConfirmingSignOut = true
            } label: {
                SettingsRow(title: vm.signOutTitle, image: Image.system.signOut)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .overlay(alignment: .trailing) {
                        if vm.isSigningOut {
                            ProgressView()
                        }
                    }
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
                SettingsRow(title: vm.wipeTitle, image: Image.system.trash, isDestructive: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .overlay(alignment: .trailing) {
                        if vm.isWiping {
                            ProgressView()
                        }
                    }
            }
            .disabled(vm.isSigningOut || vm.isWiping || vm.isLinkingApple)
        } footer: {
            FormHint(text: vm.wipeFooter)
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
