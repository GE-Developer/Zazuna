//
//  SettingsView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import StoreKit
import SwiftUI
import UIKit

struct SettingsView: View {
    @Environment(\.openURL) private var openURL
    
    @State private var vm = SettingsViewModel()
    
    var body: some View {
        NavigationStack {
            content
                .navigationTitle(vm.title)
                .toolbar { toolbar }
                .navigationDestination(isPresented: $vm.isDeveloperShown) {
                    NavigationLazyView(DeveloperView())
                }
        }
        .barStyle()
        .paywall($vm.paywall)
    }
}

// MARK: - Builder
extension SettingsView {
    private var content: some View {
        List {
            header
            account
            premium
            preferences
            customization
            manage
            about
        }
        .listScreenStyle()
    }
    
    private var account: some View {
        Section {
            NavigationLink {
                NavigationLazyView(AccountView())
            } label: {
                SettingsRow(title: vm.accountTitle, image: Image.system.account, value: vm.accountText, valueTruncation: .middle)
            }
        }
        .listRowBackground(Color.zazuna.groupBackground)
    }
    
    @ViewBuilder
    private var premium: some View {
        if vm.isPremium {
            Section {
                PremiumRow(title: vm.premiumTitle, value: vm.premiumText)
                    .listRowBackground(PremiumShine())
                
                if vm.hasSubscription {
                    Button(action: manageSubscription) {
                        SettingsRow(title: vm.manageSubscriptionTitle, image: Image.system.manage)
                    }
                    .listRowBackground(Color.zazuna.groupBackground)
                }
            } footer: {
                if vm.hasDoublePremium {
                    Text(vm.doublePremiumText)
                        .foregroundStyle(Color.zazuna.secondaryText)
                }
            }
        } else {
            Section {
                Button(action: { vm.paywall = .general }) {
                    PremiumBanner(title: vm.premiumTitle, message: vm.premiumMessage)
                }
                .listRowBackground(Gradient.premiumFill)
            }
        }
    }
    
    private var preferences: some View {
        Section {
            link(vm.currencyTitle, Image.system.currency, vm.currencyCode) {
                CurrencyPickerView(selection: $vm.currencyCode)
            }
            link(vm.entryTitle, Image.system.edit, vm.entryText) {
                CurrencyPickerView(selection: $vm.entryChoice, follow: vm.entryFollow)
            }
        } header: {
            SectionTitle(title: vm.preferencesTitle, isSecondary: true)
        } footer: {
            FormHint(text: vm.currencyFooter)
        }
        .listRowBackground(Color.zazuna.groupBackground)
    }
    
    private var customization: some View {
        Section {
            link(vm.appearanceTitle, Image.system.appearance) { AppearanceView() }
            link(vm.languageTitle, Image.system.language, vm.languageText) { LanguageView() }
            hapticsToggle
        } header: {
            SectionTitle(title: vm.customizationTitle, isSecondary: true)
        }
        .listRowBackground(Color.zazuna.groupBackground)
    }
    
    private var manage: some View {
        Section {
            link(vm.exportTitle, Image.system.share, vm.exportFormat) { ExportView() }
            HStack(spacing: 8) {
                SettingsRow(title: vm.importTitle, image: Image.system.importData)
                Image.system.ai
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(Color.zazuna.ai)
                    .accessibilityHidden(true)
            }
        } header: {
            SectionTitle(title: vm.dataTitle, isSecondary: true)
        }
        .listRowBackground(Color.zazuna.groupBackground)
    }
    
    private var about: some View {
        Section {
            ExternalRow(title: vm.rateTitle, image: Image.system.rate, url: AppLink.review.url)
            shareApp
            link(vm.sourcesTitle, Image.system.sources) { DataSourcesView() }
            ExternalRow(title: vm.privacyTitle, image: Image.system.privacy, url: AppLink.privacy.url)
            ExternalRow(title: vm.termsTitle, image: Image.system.terms, url: AppLink.terms.url)
            link(vm.projectTitle, Image.system.project) { AboutProjectView() }
        } header: {
            SectionTitle(title: vm.aboutTitle, isSecondary: true)
        }
        .listRowBackground(Color.zazuna.groupBackground)
    }
    
    @ViewBuilder
    private var shareApp: some View {
        if let url = vm.appStoreURL {
            ShareLink(item: url) {
                SettingsRow(title: vm.shareTitle, image: Image.system.share)
            }
        }
    }
    
    private var header: some View {
        Section {
            AppVersion(
                greeting: { vm.greeting(at: $0) },
                shortGreeting: { vm.shortGreeting(at: $0) },
                version: vm.versionText,
                isHighlighted: vm.isVersionArmed,
                onLongPress: vm.armVersion,
                onTaps: vm.openDeveloper
            )
            .onDisappear(perform: vm.disarmVersion)
            .listRowBackground(Color.zazuna.clear)
        }
    }
    
    @ViewBuilder
    private var hapticsToggle: some View {
        if vm.hasHaptics {
            Toggle(isOn: $vm.isHapticsOn) {
                SettingsRow(title: vm.hapticsTitle, image: Image.system.haptics)
            }
        }
    }
    
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            CloseButton(title: vm.closeTitle)
        }
    }
    
    private func link<Destination: View>(
        _ title: String,
        _ image: Image,
        _ value: String = "",
        @ViewBuilder destination: @escaping () -> Destination
    ) -> some View {
        NavigationLink {
            NavigationLazyView(destination())
        } label: {
            SettingsRow(title: title, image: image, value: value)
        }
    }
}

// MARK: - Logic
extension SettingsView {
    private func manageSubscription() {
        Task {
            let scene = UIApplication.shared.connectedScenes.first { $0.activationState == .foregroundActive } as? UIWindowScene
            
            if let scene, (try? await AppStore.showManageSubscriptions(in: scene)) != nil {
                await vm.refreshPurchases()
            } else {
                vm.subscriptionsURL.map { openURL($0) }
            }
        }
    }
}
