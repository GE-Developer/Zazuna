//
//  AIConsentView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct AIConsentView: View {
    @Environment(\.dismiss) private var dismiss
    
    @Bindable var vm: AIConsentViewModel
    
    var body: some View {
        content
            .safeAreaInset(edge: .bottom, spacing: 0) { actions }
            .errorAlert(vm.errorTitle, okTitle: vm.titles.ok, message: $vm.errorMessage)
            .interactiveDismissDisabled(vm.isSaving)
    }
}

// MARK: - Builder
extension AIConsentView {
    private var content: some View {
        List {
            IntroSection(image: Image.system.privacy, title: vm.title, message: vm.message)
            uses
            privacy
        }
        .listScreenStyle()
    }
    
    private var uses: some View {
        Section {
            ForEach(vm.uses) { use in
                ListRow(height: .message) {
                    Image.system.aiUse(use)
                        .imageScale(.large)
                        .foregroundStyle(Color.zazuna.mainText)
                        .accessibilityHidden(true)
                } title: {
                    RowTitles(title: use.title, subtitle: use.message, subtitleFont: .footnote, lines: nil)
                } value: {
                    EmptyView()
                }
                .accessibilityElement(children: .combine)
            }
        } footer: {
            FormHint(text: vm.footer)
        }
        .listRowBackground(Color.zazuna.groupBackground)
    }
    
    private var privacy: some View {
        Section {
            ExternalRow(title: vm.privacyTitle, image: Image.system.privacy, url: AppLink.privacy.url)
        }
        .listRowBackground(Color.zazuna.groupBackground)
    }
    
    private var actions: some View {
        VStack(spacing: Metrics.spaceXS) {
            Button(action: { allow() }) {
                Text(vm.allowTitle)
                    .font(.headline)
                    .opacity(vm.isSaving ? 0 : 1)
                    .overlay {
                        if vm.isSaving {
                            ProgressView()
                                .tint(Color.zazuna.onAccent)
                        }
                    }
                    .frame(maxWidth: .infinity, minHeight: Metrics.hitTarget)
            }
            .prominentButtonStyle()
            .buttonBorderShape(.capsule)
            .tint(Color.zazuna.accentStrong)
            .allowsHitTesting(!vm.isSaving)
            .accessibilityLabel(vm.allowTitle)
            
            Button(action: { dismiss() }) {
                Text(vm.laterTitle)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.zazuna.accentStrong)
                    .frame(maxWidth: .infinity, minHeight: Metrics.hitTarget)
                    .contentShape(.rect)
            }
            .buttonStyle(.pressableText)
            .pointerHighlight(.capsule)
            .keyboardShortcut(.cancelAction)
            .disabled(vm.isSaving)
            .opacity(vm.isSaving ? Metrics.disabledOpacity : 1)
        }
        .frame(maxWidth: Metrics.authMaxWidth)
        .frame(maxWidth: .infinity)
        .padding(.horizontal)
        .padding(.vertical, Metrics.barInset)
        .background(.bar)
    }
}

// MARK: - Logic
extension AIConsentView {
    private func allow() {
        Task {
            await vm.allow()
        }
    }
}
