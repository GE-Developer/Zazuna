//
//  DeveloperView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct DeveloperView: View {
    @State private var vm = DeveloperViewModel()
    
    var body: some View {
        content
            .navigationTitle(vm.title)
            .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Builder
extension DeveloperView {
    private var content: some View {
        List {
            notice
            
            if vm.isUnlocked {
                premium
                lock
            } else {
                unlock
            }
        }
        .compactTopMargin()
        .scrollDismissesKeyboard(.immediately)
        .listScreenStyle()
    }
    
    private var notice: some View {
        Section {
            Text(vm.notice)
                .font(.footnote)
                .foregroundStyle(Color.zazuna.secondaryText)
        }
        .listRowBackground(Color.zazuna.groupBackground)
    }
    
    private var unlock: some View {
        Section {
            SecureField(vm.codePlaceholder, text: $vm.code)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.go)
                .onSubmit(vm.unlock)
            
            Button(action: vm.unlock) {
                SettingsRow(title: vm.unlockTitle, image: Image.system.unlock)
            }
            .disabled(!vm.canUnlock)
        }
        .listRowBackground(Color.zazuna.groupBackground)
    }
    
    private var premium: some View {
        Section {
            Toggle(isOn: $vm.isPremiumOn) {
                SettingsRow(title: vm.premiumTitle, image: Image.system.premium)
            }
        } footer: {
            FormHint(text: vm.premiumFooter)
        }
        .listRowBackground(Color.zazuna.groupBackground)
    }
    
    private var lock: some View {
        Section {
            Button(action: vm.lock) {
                SettingsRow(title: vm.lockTitle, image: Image.system.lock)
            }
        }
        .listRowBackground(Color.zazuna.groupBackground)
    }
}
